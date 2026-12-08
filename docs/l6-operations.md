# L6 observability, security, and secrets

This document describes the L6 controls implemented in Terraform and the checks still required in AWS. A configuration in Git is not evidence that the control has been applied or demonstrated.

## Centralized logs

Terraform creates `/clienta/vikunja/frontend` and `/clienta/vikunja/backend` CloudWatch Logs groups with seven-day retention and a private `com.amazonaws.us-east-1.logs` interface endpoint. No NAT gateway is required for application log delivery.

The checksum-pinned CloudWatch Agent package is downloaded by `scripts/package-app.ps1`, uploaded to the private artifact bucket, and installed during instance bootstrap. The frontend group collects Nginx access/error logs, frontend bootstrap output, and Nginx/cloud-init journald entries. The backend group collects Vikunja, seed-service, cloud-init, and bootstrap journald entries. Nginx access records include a request ID, URI path (not query string), status, upstream address/status, and timing fields; the same request ID is forwarded to the API.

Before expecting logs, verify that the AWS Academy `LabInstanceProfile` allows the CloudWatch Agent to create log streams and write events, and that instances can read the agent RPM from the artifact bucket. The profile is provided outside this Terraform configuration and cannot be changed here. A missing permission must be reported as a deployment blocker, not mistaken for successful log delivery.

After deployment, verify new events in both groups. To collect recent errors or trace a request:

```powershell
.\scripts\collect-l6-diagnostics.ps1 -SinceMinutes 30
.\scripts\collect-l6-diagnostics.ps1 -SinceMinutes 30 -RequestId "<request-id>"
```

Review the output and redact user identifiers or other sensitive data before sharing it.

## Alarms and live demonstration

Terraform defines two ASG-average CPU alarms (frontend and backend, above 80% for two consecutive five-minute periods) and two ALB target-4xx alarms (public and internal, one or more 4xx responses in a one-minute period). The CPU alarm window is ten minutes; missing data is not treated as a breach. The ALB alarms are intentionally easy to trigger using a real API request, while the CPU alarms remain separate workload alerts.

After deployment, confirm that all four alarms exist. The two ALB alarms can be demonstrated without SSH by sending a deliberately nonexistent API path through the normal frontend-to-backend route:

```powershell
.\scripts\trigger-l6-alarms.ps1 -AlbDnsName (terraform -chdir=infra output -raw alb_dns_name)
```

The script waits for both alarms to reach `OK`, confirms the API returns a real 4xx response, waits for both ALB metrics to enter `ALARM`, and then waits for recovery to `OK`. This produces live metric-based state transitions; do not use `SetAlarmState` as proof. CPU alarms need sustained ASG-wide workload and remain an additional operational signal.

## Security-group rule rationale

The rules are inline Terraform rules to avoid mixing inline rules with standalone security-group rule resources. Application rules use the dedicated subnet CIDRs because the VPC and security-group modules are separate. The subnet ranges must remain dedicated to the named tiers.

| Group | Direction | Allowed traffic | Purpose |
|---|---|---|---|
| Public ALB | Ingress | TCP 80 from `0.0.0.0/0` | Public HTTP entry point; no HTTPS listener is currently configured. |
| Public ALB | Egress | TCP 80 to frontend subnet CIDRs | Forward browser requests to Nginx only. |
| Frontend | Ingress | TCP 80 from public subnet CIDRs | Receive requests from ALB nodes. |
| Frontend | Egress | TCP 8080 to frontend subnets | Nginx proxy to the internal ALB. |
| Frontend | Egress | TCP 443 to the regional S3 prefix list | Download the frontend bundle and CloudWatch Agent RPM through the S3 gateway endpoint. |
| Frontend | Egress | TCP 443 to frontend subnet CIDRs | Deliver logs to the CloudWatch Logs interface endpoint. |
| Internal ALB | Ingress/Egress | TCP 8080 from frontend subnets / to backend subnets | Forward API and CalDAV requests to backend targets. |
| Backend | Ingress | TCP 8080 from frontend subnet CIDRs | Receive traffic from the internal ALB. |
| Backend | Egress | TCP 443 to the regional S3 prefix list | Read runtime configuration and deployment artifacts; access Vikunja's S3 upload bucket through the gateway endpoint. |
| Backend | Egress | TCP 443 to frontend subnet CIDRs | Deliver logs to the CloudWatch Logs interface endpoint. |
| Backend | Egress | TCP 3306 to private data subnet CIDRs | Connect to private MySQL only. |
| RDS | Ingress | TCP 3306 from backend subnet CIDRs | Accept database connections from the backend tier only. Egress is empty. |
| Logs endpoint | Ingress | TCP 443 from frontend/backend subnet CIDRs | Accept CloudWatch Agent HTTPS requests. Egress is empty. |

There is no SSH ingress. The public ALB has no direct API/backend route: browser API and CalDAV requests reach frontend Nginx and then the internal ALB. This makes proxy errors observable in the Nginx access/error logs. Revisit subnet-CIDR rules if any unrelated workload is added to these subnets.

## Secrets and Git history

The RDS password is a sensitive Terraform input and is stored in the encrypted, private runtime-configuration object in S3. EC2 user data contains checksums and object names, not the password. Terraform state and plan files still contain sensitive values: keep them private and never commit or share them. `.gitignore` now excludes common `.tfvars`, key, credential, state, and plan files. The shared Academy instance profile still gives both tiers the same S3 permissions; verify whether the lab permits narrower per-tier roles.

Run a local all-history scan before the presentation. If Gitleaks is installed:

```powershell
gitleaks git --log-opts=--all --redact .
```

An all-ref Gitleaks scan completed locally in both worktrees: 95 commits scanned and no leaks reported. Gitleaks emitted an extraction warning for a historical temporary Word lock file, so review that artifact manually or repeat the scan after addressing it. Do not copy secret values into reports. Rotate any genuine credential found and replace the previously exposed database password before deployment or presentation.

## Read-only Boto3 audit

The operational audit reports tagged Vikunja security groups, expected CPU and ALB alarms, and whether both log groups have received events. It does not change AWS resources or print credentials.

```powershell
python -m pip install -r scripts/requirements-ops.txt
.\scripts\run-l6-audit.ps1 -Profile default
.\scripts\export-l6-security-groups.ps1 -Profile default
python -m unittest discover -s scripts -p "test_*.py"
```

Both PowerShell scripts save timestamped JSON reports under `$env:TEMP` and print the report contents. The security-group export includes each project's ingress/egress rules, while the Boto3 audit summarizes risky patterns, alarm state/configuration, and log arrival. Add `-OutputPath` to either script to choose another report location; omit `-Profile` to use the normal AWS credential chain.

The profile needs read-only `ec2:DescribeVpcs`, `ec2:DescribeSecurityGroups`, `cloudwatch:DescribeAlarms`, `logs:DescribeLogGroups`, and `logs:DescribeLogStreams` permissions. Treat the report as a point-in-time check; live alarm transitions, successful log ingestion, and cost review still require explicit evidence.
