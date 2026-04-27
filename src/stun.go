package main

import (
	"bufio"
	"crypto/rand"
	"encoding/binary"
	"flag"
	"fmt"
	"net"
	"os"
	"strings"
	"time"
)

const (
	stunServer  = "stun1.l.google.com:19302"
	magicCookie = 0x2112A442
)

func main() {
	interval := flag.Int("i", 5, "Interval in seconds between packets")
	localIP := flag.String("ip", "", "Local IP to listen on")
	localPort := flag.Int("port", 5000, "Local UDP port to listen on")
	flag.Parse()

	// TEST
	laddr := &net.UDPAddr{
	    IP:   net.ParseIP(*localIP),
	    Port: *localPort,
	}
	conn2, err := net.ListenUDP("udp4", laddr)
	if err != nil {
		fmt.Printf("Failed to listen: %v\n", err)
		os.Exit(1)
	}
	performSTUN(conn2, "stun.nextcloud.com:443")
	conn2.Close()

	// Listen on a fixed local port. Using the same 'conn' ensures we stay on this port.
	conn, err := net.ListenUDP("udp4", laddr)
	if err != nil {
		fmt.Printf("Failed to listen: %v\n", err)
		os.Exit(1)
	}
	defer conn.Close()

	fmt.Printf("Listening on :%d...\n", *localPort)

	// 1. Get a response from the STUN server, parse it, and print it.
	performSTUN(conn, stunServer)

	// 2. Listen on the same socket for incoming UDP connections (in a separate goroutine)
	go startListener(conn)

	// 3. Accept a <ipv4>:<port> combo from stdin and start sending UDP packets to it every X seconds
	fmt.Print("Enter target <ipv4>:<port> to start sending packets: ")
	reader := bufio.NewReader(os.Stdin)
	target, _ := reader.ReadString('\n')
	target = strings.TrimSpace(target)

	if target != "" {
		startSender(conn, target, *interval)
	} else {
		fmt.Println("No target address provided. Sender will not start. Listener is active.")
		// Keep main alive since the listener is in a goroutine
		select {}
	}
}

func performSTUN(conn net.PacketConn, stunServer string) {
	// Build STUN binding request
	req := make([]byte, 20)
	binary.BigEndian.PutUint16(req[0:2], 0x0001) // Binding Request
	binary.BigEndian.PutUint16(req[2:4], 0x0000) // Length
	binary.BigEndian.PutUint32(req[4:8], magicCookie)

	// random transaction ID
	_, err := rand.Read(req[8:20])
	if err != nil {
		fmt.Printf("Random read error: %v\n", err)
		return
	}

	// Resolve STUN server
	addr, err := net.ResolveUDPAddr("udp", stunServer)
	if err != nil {
		fmt.Printf("Resolve STUN error: %v\n", err)
		return
	}

	// Send request to STUN server
	_, err = conn.WriteTo(req, addr)
	if err != nil {
		fmt.Printf("Send STUN error: %v\n", err)
		return
	}

	// Buffer for incoming packets
	buf := make([]byte, 1024)

	// Wait for the STUN response
	conn.SetReadDeadline(time.Now().Add(3 * time.Second))
	n, from, err := conn.ReadFrom(buf)
	if err != nil {
		fmt.Printf("STUN Response Error: %v\n", err)
		return
	}
	// Reset deadline for subsequent reads
	conn.SetReadDeadline(time.Time{})

	fmt.Printf("Received %d bytes from STUN server %s\n", n, from)
	parseSTUN(buf[:n])
}

func startListener(conn net.PacketConn) {
	buf := make([]byte, 2048)
	for {
		n, from, err := conn.ReadFrom(buf)
		if err != nil {
			fmt.Printf("Read error: %v\n", err)
			return
		}

		// Basic check to avoid printing STUN responses again if they arrive late
		if n >= 20 && binary.BigEndian.Uint32(buf[4:8]) == magicCookie {
			continue
		}

		fmt.Printf("[%s] Received %d bytes from %s: %s\n",
			time.Now().Format("15:04:05"), n, from, string(buf[:n]))
	}
}

func startSender(conn net.PacketConn, target string, interval int) {
	addr, err := net.ResolveUDPAddr("udp", target)
	if err != nil {
		fmt.Printf("Invalid target address: %v\n", err)
		return
	}

	fmt.Printf("Starting sender to %s every %d seconds...\n", target, interval)

	for {
		// Align to the next X-second mark (e.g., 15:11:00, 15:11:05, etc.)
		now := time.Now()
		nextTick := now.Truncate(time.Duration(interval) * time.Second).Add(time.Duration(interval) * time.Second)
		time.Sleep(time.Until(nextTick))

		msg := []byte(fmt.Sprintf("Hello from %s at %s", conn.LocalAddr().String(), time.Now().Format("15:04:05")))
		_, err := conn.WriteTo(msg, addr)
		if err != nil {
			fmt.Printf("Send error: %v\n", err)
		} else {
			fmt.Printf("[%s] Sent packet to %s\n", time.Now().Format("15:04:05"), target)
		}
	}
}

func parseSTUN(msg []byte) {
	if len(msg) < 20 {
		fmt.Println("Invalid STUN response length")
		return
	}

	// Skip header (20 bytes)
	i := 20

	for i+4 <= len(msg) {
		attrType := binary.BigEndian.Uint16(msg[i : i+2])
		attrLen := binary.BigEndian.Uint16(msg[i+2 : i+4])

		if attrType == 0x0020 { // XOR-MAPPED-ADDRESS
			if i+12 > len(msg) {
				return
			}
			family := msg[i+5]
			if family != 0x01 {
				fmt.Println("Not IPv4")
				return
			}

			// decode port
			xPort := binary.BigEndian.Uint16(msg[i+6 : i+8])
			port := xPort ^ uint16(magicCookie>>16)

			// decode IP
			xIP := msg[i+8 : i+12]
			cookie := []byte{0x21, 0x12, 0xA4, 0x42}

			ip := make([]byte, 4)
			for j := 0; j < 4; j++ {
				ip[j] = xIP[j] ^ cookie[j]
			}

			fmt.Printf("Your Public Endpoint: %d.%d.%d.%d:%d\n",
				ip[0], ip[1], ip[2], ip[3], port)
			return
		}

		// move to next attribute (4-byte aligned)
		i += 4 + int(attrLen)
	}

	fmt.Println("XOR-MAPPED-ADDRESS not found in STUN response")
}
