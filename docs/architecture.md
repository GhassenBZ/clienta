# Vikunja AWS architecture

## Application

This branch packages the official Vikunja v2.8.0 browser frontend and API as separate deployment bundles. The frontend bundle contains the static browser assets, a pinned Nginx RPM, and Nginx configuration for a multi-AZ frontend Auto Scaling group in private frontend subnets; the Vikunja API runs in a separate multi-AZ backend Auto Scaling group in private backend subnets. Account, project, and task records persist in MySQL on RDS. The backend first-boot seeder creates four real demo accounts, three shared projects, and 44 dated tasks with Kanban buckets, labels, assignments, and comments.

## Network and data path

The VPC uses `10.0.0.0/16` in `us-east-1` with two Availability Zones:

- public subnets: `10.0.1.0/24`, `10.0.2.0/24`;
- private frontend subnets: `10.0.11.0/24`, `10.0.12.0/24`;
- private backend subnets: `10.0.31.0/24`, `10.0.32.0/24`;
- private data subnets: `10.0.21.0/24`, `10.0.22.0/24`.

The public Application Load Balancer accepts HTTP on port 80 and forwards every path to the frontend target group on port 80. The browser frontend calls the same origin; frontend Nginx proxies `/api/*`, `/dav*`, and `/.well-known/caldav*` to a private internal Application Load Balancer on port 8080. The internal ALB load-balances those requests across the backend ASG in the private backend subnets. Frontend and backend health checks use `/health` and `/api/v1/info`, respectively. The RDS security group allows MySQL only from the dedicated backend subnet CIDRs. The S3 gateway endpoint lets instances in both private tiers download their bundles and runtime configuration without a NAT gateway.

## Current implementation

Terraform creates:

- the VPC, six subnets, internet gateway, and route tables;
- an internet-facing ALB, listener, frontend/backend target groups, health checks, and tier security groups;
- separate frontend and backend launch templates and Auto Scaling groups, each with a desired/minimum capacity of two and maximum capacity of four across both AZs;
- CPU target-tracking policies for both groups and rolling instance refreshes when launch templates change; Terraform does not wait for ASG desired capacity because AWS Academy may block the ASG service-linked-role validation;
- encrypted gp3 root volumes and the AWS Academy `LabInstanceProfile` for all instances;
- a private MySQL 8.0 RDS instance;
- two encrypted, private S3 buckets created by a Terraform-managed CloudFormation stack: one for deployment artifacts and one for Vikunja uploads;
- a private CloudWatch Logs interface endpoint and frontend/backend log groups, dashboard, and CPU alarms.

The artifact S3 bucket contains separately packaged frontend and backend bundles, a checksum-pinned CloudWatch Agent RPM, and a JSON runtime configuration. The bucket policy and S3 endpoint restrict EC2 `GetObject` access to those objects. The runtime configuration contains the RDS password and a stable Vikunja signing secret; backend instances download it at boot, so neither value is embedded in the repository or user data. Terraform state and the S3 object remain sensitive and must be kept private.

Frontend instances install the bundled Nginx RPM, copy the static assets, and run Nginx under systemd with SPA fallback, `/health`, and `/api/*`/CalDAV proxy locations for the internal ALB. The public ALB has no direct API/backend route or fixed-response API rule. Structured Nginx logs include a request ID, URI path without query parameters, status, upstream address/status, and timing; the ID is forwarded upstream. Backend instances run the Vikunja server and a systemd oneshot seeder that uses the CLI and API to create demo accounts with public, disposable credentials and shared projects. Public registration is enabled. The seeder checks existing records to avoid duplicating data when instances are replaced but RDS remains.

The CloudWatch Agent collects Nginx access/error logs, bootstrap logs, and selected systemd journal units. Security groups have no SSH ingress and limit ALB, application, database, S3, and Logs endpoint traffic to required ports and subnet/prefix-list destinations. See [l6-operations.md](./l6-operations.md) for rule-level justification.

## Limits and remaining work

- The frontend and backend groups each run at least two instances across the configured AZs. These settings are implemented in Terraform but have not been applied or demonstrated in AWS.
- Vikunja task attachments, uploaded avatars, project backgrounds, and generated image content use a dedicated private S3 upload bucket and are shared across the backend ASG.
- RDS retains seven days of automated backups, creates a final snapshot named `vikunja-final-snapshot` on deletion, and tags snapshots from the database. S3 artifact and upload buckets enable object versioning. A full Terraform destroy removes the database unless it is preserved/restored separately; backup and restore procedures are documented.
- Terraform state is local rather than shared and session-surviving.
- Log shipping, the dashboard, CPU and ALB 4xx alarms, and narrowed security groups are configured in Terraform but have not been applied or verified in AWS. Confirm the external Academy instance profile permits log-stream creation and writes. The Logs interface endpoint and log ingestion have additional AWS costs. Target-tracking policies also create AWS-managed scaling alarms.
- A read-only Boto3 audit and a request-ID-aware log collection helper are available. An all-ref Gitleaks scan reported no findings across 95 commits but warned that a historical temporary Word lock file could not be extracted; review that artifact. Live alarm trigger/recovery demonstrations remain outstanding. Replace the previously exposed database password before deployment or presentation.
- The previous `clienta-architecture-*.drawio` files are historical Clienta diagrams and do not describe the current Vikunja deployment.

## Progress against the cahier des charges

The brief defines seven sequential deliverables; L3 is an intermediate milestone, not the finished project. Repository evidence does not establish that a live AWS deployment, classroom demonstration, or approval has passed.

| Deliverable | Required outcome | Current evidence and status |
|---|---|---|
| L1 — Subject and requirements | Approved application choice, stakeholders, measurable objectives, high-level diagram | Vikunja is now the selected workload and is implemented for hosting. An L1 approval record and agreed measurable objectives are not documented here; status not verified. |
| L2 — Architecture and budget | Detailed target architecture, service decisions, AWS Calculator estimate, configured budget alarm | The deployment topology and cost drivers are documented, but a calculator-based estimate and configured budget alarm are not evidenced; incomplete. |
| L3 — Network and compute | Multi-AZ VPC/subnets, routing, security groups, first EC2, egress decision, IaC modules, state plan, destroy script | VPC, subnets, route tables, security groups, separate frontend/backend launch templates and ASGs, S3 gateway endpoint, modular Terraform, and a destroy script are present. The no-NAT egress choice is documented. Terraform state remains local; mostly implemented. |
| L4 — High availability | ALB health checks, multi-AZ Auto Scaling group with at least two instances, end-to-end availability, replacement demonstration | Separate frontend/backend ASGs have minimum/desired capacity two, target-tracking scaling policies, and rolling instance refresh configuration. No AWS apply, load/failure test, or replacement demonstration has been completed; implementation configured, operational evidence outstanding. |
| L5 — Data and backup | Private RDS, app-only database access, automated backups and demonstrated restore, real S3 use, full rebuild demonstration | Private RDS, seven-day automated backups, final-snapshot configuration, versioned S3 buckets, and upload cleanup are configured. Backup/restore and full-rebuild demonstrations are not evidenced; partially implemented. |
| L6 — Monitoring, security, and cost | Centralized CloudWatch logs, dashboard, two working alarms, hardened security, secret management, measured cost and quantified optimization | CloudWatch log shipping, dashboard, two CPU alarms, two API-triggerable ALB 4xx alarms, no-SSH rules, request tracing, secret exclusions, and a read-only Boto3 audit are configured in code. AWS log delivery and live alarm transitions, review of the historical lock-file scan warning, measured cost, and quantified optimization still need evidence. Partially implemented; not yet demonstrated. |
| L7 — Operations and defense | Load/failure testing, incident report, finalized runbook, live destroy/rebuild and presentation | A destroy script exists, but load/failure tests, an incident report, an operations runbook, and live destroy/rebuild evidence are not documented. Not complete. |
