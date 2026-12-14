# ---------------------------------------------------------------------------
# Security Groups (stateful): a origem das regras e outro SG, nao um CIDR.
# As regras ficam em recursos separados para evitar dependencia circular.
# ---------------------------------------------------------------------------

resource "aws_security_group" "alb" {
  name        = "${local.name}-alb-sg"
  description = "ALB - HTTP vindo da internet"
  vpc_id      = aws_vpc.this.id

  tags = {
    Name = "${local.name}-alb-sg"
  }
}

resource "aws_security_group" "app" {
  name        = "${local.name}-app-sg"
  description = "Instancias - HTTP somente vindo do ALB"
  vpc_id      = aws_vpc.this.id

  tags = {
    Name = "${local.name}-app-sg"
  }
}

resource "aws_vpc_security_group_ingress_rule" "alb_http_from_internet" {
  # checkov:skip=CKV_AWS_260:ALB publico por desenho: a internet so fala com ele, na porta 80
  security_group_id = aws_security_group.alb.id
  description       = "HTTP da internet"
  ip_protocol       = "tcp"
  from_port         = 80
  to_port           = 80
  cidr_ipv4         = "0.0.0.0/0"
}

resource "aws_vpc_security_group_egress_rule" "alb_http_to_app" {
  security_group_id            = aws_security_group.alb.id
  description                  = "HTTP para as instancias"
  ip_protocol                  = "tcp"
  from_port                    = 80
  to_port                      = 80
  referenced_security_group_id = aws_security_group.app.id
}

resource "aws_vpc_security_group_ingress_rule" "app_http_from_alb" {
  # checkov:skip=CKV_AWS_260:Falso positivo: a origem e o SG do ALB, nao 0.0.0.0/0
  security_group_id            = aws_security_group.app.id
  description                  = "HTTP somente do ALB"
  ip_protocol                  = "tcp"
  from_port                    = 80
  to_port                      = 80
  referenced_security_group_id = aws_security_group.alb.id
}

# Saida das instancias: HTTPS (Session Manager, repositorios) e HTTP (dnf).
# Nenhuma regra de entrada para a porta 22: o acesso e pelo Session Manager.
resource "aws_vpc_security_group_egress_rule" "app_https_out" {
  security_group_id = aws_security_group.app.id
  description       = "HTTPS para a internet (via NAT) e para o S3 (via endpoint)"
  ip_protocol       = "tcp"
  from_port         = 443
  to_port           = 443
  cidr_ipv4         = "0.0.0.0/0"
}

resource "aws_vpc_security_group_egress_rule" "app_http_out" {
  security_group_id = aws_security_group.app.id
  description       = "HTTP para repositorios de pacotes (via NAT)"
  ip_protocol       = "tcp"
  from_port         = 80
  to_port           = 80
  cidr_ipv4         = "0.0.0.0/0"
}

# ---------------------------------------------------------------------------
# Network ACL das subnets privadas (stateless): a volta precisa de regra
# explicita, nas portas efemeras 1024-65535.
# A regra de DNS (UDP 53) foi omitida de proposito: a NACL nao filtra o
# trafego para o resolvedor da VPC (VPC+2).
# ---------------------------------------------------------------------------

locals {
  nacl_ingress = [
    { rule = 100, from = 80, to = 80, cidr = var.public_subnet_cidrs[0] },
    { rule = 110, from = 80, to = 80, cidr = var.public_subnet_cidrs[1] },
    { rule = 120, from = 1024, to = 65535, cidr = "0.0.0.0/0" },
  ]

  nacl_egress = [
    { rule = 100, from = 443, to = 443, cidr = "0.0.0.0/0" },
    { rule = 110, from = 80, to = 80, cidr = "0.0.0.0/0" },
    { rule = 130, from = 1024, to = 65535, cidr = var.public_subnet_cidrs[0] },
    { rule = 140, from = 1024, to = 65535, cidr = var.public_subnet_cidrs[1] },
  ]
}

# Sem regras inline: uma NACL nova nega tudo, e as regras vem dos recursos abaixo.
resource "aws_network_acl" "private" {
  vpc_id     = aws_vpc.this.id
  subnet_ids = aws_subnet.private[*].id

  tags = {
    Name = "${local.name}-nacl-private"
  }
}

resource "aws_network_acl_rule" "private_ingress" {
  for_each = { for r in local.nacl_ingress : tostring(r.rule) => r }

  network_acl_id = aws_network_acl.private.id
  rule_number    = each.value.rule
  egress         = false
  protocol       = "tcp"
  rule_action    = "allow"
  cidr_block     = each.value.cidr
  from_port      = each.value.from
  to_port        = each.value.to
}

resource "aws_network_acl_rule" "private_egress" {
  for_each = { for r in local.nacl_egress : tostring(r.rule) => r }

  network_acl_id = aws_network_acl.private.id
  rule_number    = each.value.rule
  egress         = true
  protocol       = "tcp"
  rule_action    = "allow"
  cidr_block     = each.value.cidr
  from_port      = each.value.from
  to_port        = each.value.to
}
