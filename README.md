# Vikunja on AWS

This branch deploys the official Vikunja v2.8.0 server with a private MySQL database and a small, pre-seeded workspace. The seed creates real database-backed accounts, shared projects, Kanban tasks, labels, assignments, comments, and dated tasks for the Gantt view.

## Demo accounts

All four accounts use the same disposable lab password:

| Username | Display name |
| --- | --- |
| `lisa.chen` | Lisa Chen |
| `marco.rossi` | Marco Rossi |
| `amina.khan` | Amina Khan |
| `noah.martin` | Noah Martin |

**Password for each account:** `VikunjaDemo2026`

The email addresses use the reserved `.test` domain. Public registration is enabled for the lab. These shared credentials are intentionally public demo credentials; do not reuse them outside this isolated lab. The seed runs on first boot and is idempotent when the instance is replaced while the database remains.

The three shared projects are **Office Move**, **Product Launch**, and **Team Retreat**. Each gets Vikunja's standard List, Gantt, Table, and Kanban views. The Kanban boards use To-Do, Doing, and Done buckets, with dated tasks, labels, assignments, and comments.

## Package and deploy

The package script requires Windows PowerShell, `tar.exe`, Go 1.27 or newer, Node.js 24 or newer, pnpm 12.16.1, and workstation internet access. It verifies checksums for the official Vikunja v2.8.0 server release, source archive, and Nginx 1.28.2 RPM, patches and rebuilds the Linux AMD64 Vikunja backend for EC2 instance-role S3 credentials, builds the frontend, and creates separate frontend and backend bundles in `build\`.

Configure the AWS Academy credentials in the AWS CLI profile, then run these commands from the repository root:

```powershell
aws sts get-caller-identity
.\scripts\package-app.ps1
terraform -chdir=infra init
terraform -chdir=infra fmt -recursive
terraform -chdir=infra validate
terraform -chdir=infra plan -out=tfplan
terraform -chdir=infra apply tfplan
```

Terraform prompts for the RDS master password. Choose at least 16 characters and keep the value out of the repository. The password is marked sensitive, but Terraform state and plan files still contain sensitive infrastructure data; keep them private and never commit or share them.

After deployment, open `http://<alb_dns_name>` using the value from:

```powershell
terraform -chdir=infra output -raw alb_dns_name
```

## Current deployment

- Public HTTP Application Load Balancer in two public subnets.
- Separate frontend and backend EC2 Auto Scaling groups, each spanning two Availability Zones, with a minimum and desired capacity of two and a maximum of four.
- Frontend instances run in private frontend subnets and backend instances run in private backend subnets. Instances have no public IP. The public ALB sends static traffic to frontend instances, and frontend Nginx proxies `/api/*`, `/dav*`, and CalDAV paths to an internal ALB. The internal ALB distributes API traffic to the backend ASG.
- The public ALB serves the frontend by default. Frontend Nginx proxies `/api/*`, `/dav*`, and `/.well-known/caldav*` to a private internal ALB, which routes traffic to the backend ASG.
- CPU target-tracking policies scale each ASG toward 60% average utilization. Launch-template changes use rolling instance refreshes. Terraform creates ASGs without waiting for instance capacity because AWS Academy may block the ASG service-linked-role validation even when console ASGs succeed.
- Private MySQL 8.0 RDS in the data subnets.
- A private, encrypted S3 bucket stores separate frontend/backend bundles and the runtime configuration. The existing `LabInstanceProfile` can download only those objects through the S3 gateway endpoint; no custom IAM role or NAT gateway is created.
- The database password and a derived JWT secret are stored in the private S3 runtime configuration, not in the repository or EC2 user data. The EC2 instance downloads that configuration at boot.
- The backend ALB health check uses Vikunja's unauthenticated `/api/v1/info` endpoint; the frontend health check uses `/health`.

Vikunja stores accounts and project/task data in RDS. Task attachments, uploaded avatars, project backgrounds, and generated image content are stored in the dedicated private Vikunja uploads S3 bucket, shared across every backend instance.

## Data and destroy warning

The bootstrap seed repopulates the four demo accounts and three sample projects when it encounters a fresh database. RDS now retains seven days of automated backups and creates a final snapshot named `vikunja-final-snapshot` during deletion. S3 bucket versioning preserves uploaded-object history. Before destroy, the Terraform cleanup removes upload objects and versions so CloudFormation can delete the bucket. Use `scripts/backup-data.ps1` for a manual RDS snapshot and a local copy of the upload bucket before destructive operations.

```powershell
terraform -chdir=infra plan -destroy -out=destroy.tfplan
terraform -chdir=infra apply destroy.tfplan
```

### Backup and restore

Before destroy, create a manual RDS snapshot and copy the upload bucket:

```powershell
.\scripts\backup-data.ps1
```

Verify the snapshot and S3 backup:

```powershell
aws rds describe-db-snapshots --db-snapshot-identifier vikunja-manual-<timestamp>
Get-ChildItem backups\<timestamp>\s3-uploads
```

To restore RDS, create a new database instance from the snapshot in AWS. For example:

```powershell
aws rds restore-db-instance-from-db-snapshot `
  --db-instance-identifier vikunja-db-restored `
  --db-snapshot-identifier vikunja-manual-<timestamp>
```

Restore the upload files back into the upload bucket and update the Vikunja runtime configuration only after confirming the restored database endpoint.

## Repository notes

- `vikunja\` - demo seed script and database-backed sample data.
- `infra\` - Terraform configuration and AWS modules.
- `scripts\` - release packaging and deployment helpers.

Terraform uses fixed project names, `us-east-1`, the existing `LabInstanceProfile`, and the repository's configured network ranges. No AWS credentials, Terraform state, plan files, or downloaded release binaries belong in Git.
