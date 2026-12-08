resource "aws_cloudwatch_log_group" "frontend" {
  name              = "/clienta/vikunja/frontend"
  retention_in_days = 7

  tags = {
    Name    = "vikunja-frontend-logs"
    Project = "vikunja"
  }
}

resource "aws_cloudwatch_log_group" "backend" {
  name              = "/clienta/vikunja/backend"
  retention_in_days = 7

  tags = {
    Name    = "vikunja-backend-logs"
    Project = "vikunja"
  }
}

resource "aws_cloudwatch_metric_alarm" "frontend_cpu" {
  alarm_name          = "vikunja-frontend-high-cpu"
  alarm_description   = "Frontend ASG average CPU is above 80 percent."
  comparison_operator = "GreaterThanThreshold"
  evaluation_periods  = 2
  metric_name         = "CPUUtilization"
  namespace           = "AWS/EC2"
  period              = 300
  statistic           = "Average"
  threshold           = 80
  treat_missing_data  = "notBreaching"

  dimensions = {
    AutoScalingGroupName = "vikunja-frontend-asg"
  }

  tags = {
    Project = "vikunja"
  }
}

resource "aws_cloudwatch_metric_alarm" "backend_cpu" {
  alarm_name          = "vikunja-backend-high-cpu"
  alarm_description   = "Backend ASG average CPU is above 80 percent."
  comparison_operator = "GreaterThanThreshold"
  evaluation_periods  = 2
  metric_name         = "CPUUtilization"
  namespace           = "AWS/EC2"
  period              = 300
  statistic           = "Average"
  threshold           = 80
  treat_missing_data  = "notBreaching"

  dimensions = {
    AutoScalingGroupName = "vikunja-backend-asg"
  }

  tags = {
    Project = "vikunja"
  }
}

resource "aws_cloudwatch_metric_alarm" "public_alb_4xx" {
  alarm_name          = "vikunja-public-alb-target-4xx"
  alarm_description   = "A request returned a client error from the public ALB frontend target."
  comparison_operator = "GreaterThanOrEqualToThreshold"
  evaluation_periods  = 1
  metric_name         = "HTTPCode_Target_4XX_Count"
  namespace           = "AWS/ApplicationELB"
  period              = 60
  statistic           = "Sum"
  threshold           = 1
  treat_missing_data  = "notBreaching"

  dimensions = {
    LoadBalancer = var.public_alb_arn_suffix
  }

  tags = {
    Project = "vikunja"
  }
}

resource "aws_cloudwatch_metric_alarm" "internal_alb_4xx" {
  alarm_name          = "vikunja-internal-alb-target-4xx"
  alarm_description   = "A request returned a client error from the internal API ALB target."
  comparison_operator = "GreaterThanOrEqualToThreshold"
  evaluation_periods  = 1
  metric_name         = "HTTPCode_Target_4XX_Count"
  namespace           = "AWS/ApplicationELB"
  period              = 60
  statistic           = "Sum"
  threshold           = 1
  treat_missing_data  = "notBreaching"

  dimensions = {
    LoadBalancer = var.internal_alb_arn_suffix
  }

  tags = {
    Project = "vikunja"
  }
}

resource "aws_cloudwatch_dashboard" "main" {
  dashboard_name = "vikunja-operational"

  dashboard_body = jsonencode({
    widgets = [
      {
        type   = "metric"
        width  = 12
        height = 6
        properties = {
          title  = "Frontend and backend ASG CPU"
          region = "us-east-1"
          view   = "timeSeries"
          period = 300
          stat   = "Average"
          metrics = [
            ["AWS/EC2", "CPUUtilization", "AutoScalingGroupName", "vikunja-frontend-asg"],
            ["AWS/EC2", "CPUUtilization", "AutoScalingGroupName", "vikunja-backend-asg"],
          ]
        }
      },
      {
        type   = "metric"
        x      = 0
        y      = 6
        width  = 12
        height = 6
        properties = {
          title  = "Public and internal ALB target 4xx responses"
          region = "us-east-1"
          view   = "timeSeries"
          period = 60
          stat   = "Sum"
          metrics = [
            ["AWS/ApplicationELB", "HTTPCode_Target_4XX_Count", "LoadBalancer", var.public_alb_arn_suffix],
            ["AWS/ApplicationELB", "HTTPCode_Target_4XX_Count", "LoadBalancer", var.internal_alb_arn_suffix],
          ]
        }
      },
      {
        type   = "log"
        x      = 0
        y      = 12
        width  = 12
        height = 6
        properties = {
          title  = "Vikunja application log groups"
          region = "us-east-1"
          view   = "table"
          logGroups = [
            aws_cloudwatch_log_group.frontend.name,
            aws_cloudwatch_log_group.backend.name,
          ]
          query = "fields @timestamp, @message | filter @message != \"\" | sort @timestamp desc | limit 50"
        }
      },
    ]
  })
}
