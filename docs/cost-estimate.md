# Cost estimate and AWS constraints

- 2 x `t3.micro` frontend EC2 instances at ASG baseline; scales to 4
- 2 x `t3.micro` backend EC2 instances at ASG baseline; scales to 4
- 1 x `db.t3.micro` RDS MySQL instance
- Application Load Balancer with listener and target group
- Encrypted gp3 EC2 root volume
- Private S3 artifact/upload buckets with versioning, plus an S3 gateway endpoint
- CloudWatch Logs interface endpoint, seven-day log groups, dashboard, and metric alarms
- No NAT gateway or custom AMI

## Current cost scope and L2 budget work

The current Terraform branch creates four baseline EC2 instances across the two ASGs (with target-tracking scale-out up to eight total), one RDS instance, an ALB, private versioned artifact/upload S3 buckets, an S3 gateway endpoint, and a CloudWatch Logs interface endpoint. The S3 gateway endpoint has no hourly charge; the Logs interface endpoint is billed while provisioned. S3 storage/requests/object versions, log ingestion/retention, dashboards, alarms, RDS automated backups, and snapshots can add charges. The ALB, EC2, RDS, and EBS storage incur charges while they exist. Seven-day RDS backup retention and a final snapshot are enabled on this branch. Logs, dashboard, and alarms are configured but have not been applied or cost-verified. Review the AWS Calculator estimate and Academy budget before applying; destroy the stack after each lab session.

The cahier des charges requires an AWS Calculator estimate and a budget alarm at L2. This file currently records cost drivers and the no-NAT design choice, but does not contain a calculator-based monthly estimate, a quantified optimization, or evidence that a budget alarm is configured. Those items remain outstanding.
