# Requirements and project scope

- Host the selected Vikunja open-source task-management application with its browser frontend and REST API.
- Use a relational database for persistent accounts, projects, and tasks; this branch uses private MySQL 8.0 RDS.
- Provision the AWS environment with Terraform and use a real, private S3 workload for the deployment bundle and runtime configuration.
- Block public access to the artifact bucket and restrict each instance tier to the required S3 objects.
- Seed real demo accounts and database-backed projects/tasks during initial deployment, with Kanban and Gantt views populated.
- Keep secrets out of source code and EC2 user data; protect Terraform state and private runtime configuration.
- Use separate frontend/backend bundles, multi-AZ Auto Scaling groups, and ALB path routing between the browser frontend and API.
- Continue toward the cahier des charges requirements for RDS backups and restore, CloudWatch observability, cost control, and operational testing.

## L6 acceptance checks

- Ship frontend Nginx/bootstrap/cloud-init logs and backend Vikunja/seeder/system logs to CloudWatch Logs through a private VPC endpoint.
- Show two alarms enter `ALARM` and recover in a live demonstration; configured alarm resources alone do not satisfy this check.
- Remove SSH and document the purpose and source/destination of every remaining security-group rule.
- Keep credentials out of source and EC2 user data, protect state and plans, and scan all Git history locally before presenting.
- Use Boto3 for a read-only audit of current security-group findings, alarm definitions, and log arrival.

Terraform now configures the agent, log groups, dashboard, two ASG-average CPU alarms, two triggerable ALB 4xx alarms, and restricted security-group rules. These changes have not yet been applied or live-tested in AWS. Verify the AWS Academy instance profile has CloudWatch Logs write access; its policies are managed outside this repository. An all-ref Gitleaks scan found no leaks across 95 commits but warned that a historical temporary Word lock file could not be extracted; review that warning. Log delivery and alarm transitions remain evidence to collect. Automated RDS backups and versioned S3 buckets are configured on this datasaving branch, but backup/restore demonstrations remain unverified.

See [l6-operations.md](./l6-operations.md) for rule justifications, verification commands, permissions, and known constraints.
