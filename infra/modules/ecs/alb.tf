# Accepted: the ALB is the intentional public entry point for the API.
#trivy:ignore:AWS-0053
resource "aws_lb" "this" {
  name                       = "${local.prefix}-alb"
  load_balancer_type         = "application"
  internal                   = false
  subnets                    = var.public_subnet_ids
  security_groups            = [var.alb_sg_id]
  drop_invalid_header_fields = true
  enable_deletion_protection = var.alb_deletion_protection
}

resource "aws_lb_target_group" "app" {
  name                 = "${local.prefix}-tg"
  port                 = var.app_port
  protocol             = "HTTP"
  target_type          = "ip" # required for Fargate
  vpc_id               = var.vpc_id
  deregistration_delay = 30 # default is 300s, which makes deploys and destroys slow

  health_check {
    path                = "/health"
    matcher             = "200"
    interval            = 15
    timeout             = 5
    healthy_threshold   = 2
    unhealthy_threshold = 3
  }
}

# Accepted known gap: HTTP only, no domain/ACM certificate yet. See threat model.
#trivy:ignore:AWS-0054
resource "aws_lb_listener" "http" {
  load_balancer_arn = aws_lb.this.arn
  port              = 80
  protocol          = "HTTP"

  default_action {
    type             = "forward"
    target_group_arn = aws_lb_target_group.app.arn
  }
}