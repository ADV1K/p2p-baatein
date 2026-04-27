output "vpc_id" {
  description = "The ID of the VPC"
  value       = aws_vpc.main.id
}

output "public_subnet_ids" {
  description = "The ID of the public subnet"
  value       = aws_subnet.public[*].id
}

output "private_subnet_ids" {
  description = "The IDs of the private subnets"
  value       = aws_subnet.private[*].id
}

output "instance_mapping" {
  description = "Mapping of instance names to their IDs"
  value = merge(
    { for i, r in aws_instance.routers : "${local.machine_labels[i]}-router" => r.id },
    { for i, w in aws_instance.test_instances : "${local.machine_labels[i]}" => w.id }
  )
}

output "router_ids" {
  description = "The IDs of the router instances"
  value       = aws_instance.routers[*].id
}

output "worker_ids" {
  description = "The IDs of the worker instances"
  value       = aws_instance.test_instances[*].id
}
