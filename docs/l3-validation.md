# Vikunja validation and teardown

## Package and validate

From the repository root, build the bundle before running Terraform validation because the configuration hashes that archive:

```powershell
.\scripts\package-app.ps1
terraform -chdir=infra fmt -recursive
terraform -chdir=infra init -backend=false
terraform -chdir=infra validate
```

The PowerShell package script requires `tar.exe`, Go 1.27 or newer, Node.js 24 or newer, pnpm 12.16.1, and workstation internet access. It verifies pinned SHA-256 digests for the official Vikunja v2.8.0 Linux x86_64 server release and source archive, Nginx RPM, and CloudWatch Agent RPM, builds the frontend/backend bundles, and downloads the agent artifact.

## Apply

After updating the temporary AWS Academy credentials and verifying the identity:

```powershell
aws sts get-caller-identity
terraform -chdir=infra init
terraform -chdir=infra plan -out=tfplan
terraform -chdir=infra apply tfplan
terraform -chdir=infra output
```

Terraform prompts for the sensitive RDS password. Use at least 16 characters, and keep Terraform state and plan files private.

Review the plan for the VPC, six subnets, public route table and internet gateway, ALB listener, frontend/backend target groups, health checks, tier and RDS security groups, private S3 bucket and bundle/runtime/agent objects, S3 and CloudWatch Logs endpoints, log groups/dashboard/alarms, two multi-AZ ASGs, and private MySQL RDS. Confirm each ASG has a minimum/desired capacity of two and a maximum of four, and review the associated cost. Confirm there is no SSH or public API bypass/fixed-response rule, and check the rule justifications in [l6-operations.md](./l6-operations.md). RDS accepts TCP/3306 only from backend subnet CIDRs. Confirm the buckets block public access and both tiers use the existing `LabInstanceProfile` to read the required objects.

Frontend instances in private frontend subnets download and serve the static bundle through Nginx. Backend instances in private backend subnets download the API bundle and runtime configuration, start Vikunja on port 8080, and run the seeder that creates actual demo accounts and shared project data in RDS. Public registration is enabled. The public ALB serves the frontend, while frontend Nginx proxies API and CalDAV paths to the private internal ALB that routes to the backend ASG. The backend health check calls `/api/v1/info`; no NAT route is used. User uploads are stored in a separate private S3 bucket.

After applying, confirm that both CloudWatch log groups receive new events and that the external Academy role can write Logs events. Use `.\scripts\trigger-l6-alarms.ps1 -AlbDnsName (terraform -chdir=infra output -raw alb_dns_name)` to trigger both ALB 4xx alarms from a real API request and observe recovery without SSH. Run the Boto3 read-only audit and review the all-ref Gitleaks scan warning for the historical temporary Word lock file before treating secret verification as complete.

## Destroy

Before the lab session ends:

```powershell
terraform -chdir=infra plan -destroy -out=destroy.tfplan
terraform -chdir=infra apply destroy.tfplan
```

The RDS module enables seven-day automated backup retention, copy-tags-to-snapshot, and a final snapshot named `vikunja-final-snapshot`. Both S3 buckets enable object versioning. Use `scripts/backup-data.ps1` for a manual RDS snapshot and upload-bucket copy before data destruction.

Keep the local state until destruction succeeds. Generated state, plans, credentials, and `.terraform/` are ignored by Git.
