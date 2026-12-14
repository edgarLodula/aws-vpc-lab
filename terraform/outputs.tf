output "alb_dns_name" {
  description = "Endereco publico da aplicacao (abra no navegador)"
  value       = aws_lb.app.dns_name
}

output "nat_public_ip" {
  description = "IP que as instancias privadas mostram na internet (compare com ifconfig.me)"
  value       = aws_eip.nat.public_ip
}

output "vpc_id" {
  description = "ID da VPC"
  value       = aws_vpc.this.id
}

output "private_subnet_ids" {
  description = "IDs das subnets privadas"
  value       = aws_subnet.private[*].id
}
