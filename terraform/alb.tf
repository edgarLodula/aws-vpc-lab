resource "aws_lb" "app" {
  # checkov:skip=CKV_AWS_150:Protecao contra delete impediria o terraform destroy ao fim de cada sessao
  # checkov:skip=CKV_AWS_91:Access logs exigem bucket S3 com policy; fica como proximo passo
  # checkov:skip=CKV2_AWS_28:WAF tem custo mensal fixo; fora do escopo do lab
  # checkov:skip=CKV2_AWS_20:Sem dominio/certificado ainda, entao nao ha HTTPS para redirecionar
  name                       = "${local.name}-alb"
  load_balancer_type         = "application"
  internal                   = false
  security_groups            = [aws_security_group.alb.id]
  subnets                    = aws_subnet.public[*].id
  drop_invalid_header_fields = true

  tags = {
    Name = "${local.name}-alb"
  }
}

# Lista de destinos. Fica vazia: quem registra as instancias e o ASG.
resource "aws_lb_target_group" "app" {
  # checkov:skip=CKV_AWS_378:HTTP entre o ALB e as instancias dentro da VPC; HTTPS fim a fim e proximo passo
  name        = "${local.name}-tg"
  port        = 80
  protocol    = "HTTP"
  target_type = "instance"
  vpc_id      = aws_vpc.this.id

  health_check {
    path    = "/"
    matcher = "200"
  }

  tags = {
    Name = "${local.name}-tg"
  }
}

resource "aws_lb_listener" "http" {
  # checkov:skip=CKV_AWS_2:Sem dominio/certificado ACM neste lab; HTTPS e proximo passo
  # checkov:skip=CKV_AWS_103:Sem listener HTTPS, nao ha politica TLS para configurar
  load_balancer_arn = aws_lb.app.arn
  port              = 80
  protocol          = "HTTP"

  default_action {
    type             = "forward"
    target_group_arn = aws_lb_target_group.app.arn
  }
}
