# Project progress against the cahier des charges

This repository branch now deploys Vikunja with real, database-backed demo accounts and project/task data. This summary records repository evidence only; AWS deployment and live demonstration results are not verified here.

| Deliverable | Status | Summary |
|---|---|---|
| L1 — Subject and requirements | Not verified | Vikunja is the selected workload and is implemented for hosting. The approved L1 subject record and measurable objectives are not documented in this repository. |
| L2 — Architecture and budget | Incomplete | The deployment topology and cost drivers are documented. The required AWS Calculator estimate and configured budget alarm are not evidenced. |
| L3 — Network and compute | Mostly implemented | Multi-AZ VPC/subnets, security groups, separate frontend/backend launch templates and Auto Scaling groups, S3 gateway endpoint, Terraform modules, and a destroy script exist. State is local rather than shared and session-surviving. |
| L4 — High availability | Configured; not demonstrated | The ALB routes frontend and API traffic separately; both ASGs have a minimum/desired capacity of two, CPU target tracking, health checks, and rolling instance refreshes. No AWS apply, load/failure test, or replacement demonstration has been completed. |
| L5 — Data and backup | Configured; restore not demonstrated | Private MySQL RDS, seven-day automated backups, final-snapshot configuration, versioned S3 buckets, and upload cleanup are configured. Backup/restore and full-rebuild demonstrations are not evidenced. |
| L6 — Monitoring, security, and cost | Partially implemented; not demonstrated | CloudWatch Agent log shipping, private Logs endpoint, dashboard, two CPU alarms, two API-triggerable ALB 4xx alarms, no-SSH security groups, request tracing, secret exclusions, and a read-only Boto3 audit are configured in code. AWS log delivery, live alarm transitions, review of the historical lock-file scan warning, measured cost, and quantified optimization still need evidence. |
| L7 — Operations and defense | Not complete | A destroy script exists, but load/failure testing, an incident report, a final runbook, and live destroy/rebuild evidence are not documented. |

Use [architecture.md](./architecture.md) for the detailed implementation inventory and [cost-estimate.md](./cost-estimate.md) for current cost drivers and remaining L2 cost work.
