resource "aws_security_group" "alb" {
  name        = "${local.prefix}-alb-sg"
  description = "ALB: HTTP in from the internet, app port out to the app SG"
  vpc_id      = aws_vpc.this.id

  tags = { Name = "${local.prefix}-alb-sg" }
}

resource "aws_security_group" "app" {
  name        = "${local.prefix}-app-sg"
  description = "Fargate tasks: app port in from ALB, HTTPS and Postgres out"
  vpc_id      = aws_vpc.this.id

  tags = { Name = "${local.prefix}-app-sg" }
}

resource "aws_security_group" "db" {
  name        = "${local.prefix}-db-sg"
  description = "RDS: Postgres in from the app SG only"
  vpc_id      = aws_vpc.this.id

  tags = { Name = "${local.prefix}-db-sg" }
}

# ---------- ALB rules ----------
resource "aws_vpc_security_group_ingress_rule" "alb_http" {
  security_group_id = aws_security_group.alb.id
  description       = "HTTP from the internet (HTTPS is a documented known gap)"
  cidr_ipv4         = "0.0.0.0/0"
  from_port         = 80
  to_port           = 80
  ip_protocol       = "tcp"
}

resource "aws_vpc_security_group_egress_rule" "alb_to_app" {
  security_group_id            = aws_security_group.alb.id
  description                  = "App port to the app SG only"
  referenced_security_group_id = aws_security_group.app.id
  from_port                    = var.app_port
  to_port                      = var.app_port
  ip_protocol                  = "tcp"
}

# ---------- App rules ----------
resource "aws_vpc_security_group_ingress_rule" "app_from_alb" {
  security_group_id            = aws_security_group.app.id
  description                  = "App port from the ALB SG only"
  referenced_security_group_id = aws_security_group.alb.id
  from_port                    = var.app_port
  to_port                      = var.app_port
  ip_protocol                  = "tcp"
}

# Accepted: tasks must reach ECR, CloudWatch and Secrets Manager via the NAT.
# Limited to TCP 443. Future improvement: VPC endpoints instead of internet egress.
#trivy:ignore:AWS-0104
resource "aws_vpc_security_group_egress_rule" "app_https_out" {
  security_group_id = aws_security_group.app.id
  description       = "HTTPS out via NAT (ECR, CloudWatch, Secrets Manager)"
  cidr_ipv4         = "0.0.0.0/0"
  from_port         = 443
  to_port           = 443
  ip_protocol       = "tcp"
}

resource "aws_vpc_security_group_egress_rule" "app_to_db" {
  security_group_id            = aws_security_group.app.id
  description                  = "Postgres to the DB SG only"
  referenced_security_group_id = aws_security_group.db.id
  from_port                    = 5432
  to_port                      = 5432
  ip_protocol                  = "tcp"
}

# ---------- DB rules ----------
resource "aws_vpc_security_group_ingress_rule" "db_from_app" {
  security_group_id            = aws_security_group.db.id
  description                  = "Postgres from the app SG only"
  referenced_security_group_id = aws_security_group.app.id
  from_port                    = 5432
  to_port                      = 5432
  ip_protocol                  = "tcp"
}
# No egress rules on the DB SG on purpose.