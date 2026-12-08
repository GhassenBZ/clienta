# Vikunja deployment changes

This branch replaces the former Clienta application with Vikunja v2.8.0. The implementation is not yet applied or tested in AWS.

## Current implementation

- `scripts/package-app.ps1` verifies pinned Vikunja server and source archives and creates:
  - `build/vikunja-frontend.tar.gz` containing the built static browser assets, a pinned Nginx RPM, and Nginx configuration.
  - `build/vikunja-backend.tar.gz` containing the Vikunja binary, license, demo seeder, and seed data.
- The public ALB forwards all paths to the frontend target group. Frontend Nginx proxies `/api/*`, `/dav*`, and `/.well-known/caldav*` to the internal ALB; there is no public API bypass or fixed-response rule.
- Frontend instances run in private frontend subnets and backend instances run in separate private backend subnets, in two Auto Scaling groups connected by an internal ALB.
- RDS stores Vikunja accounts and project/task records. Both ASGs have a minimum and desired capacity of two and a maximum of four.
- A private S3 bucket holds deployment bundles and runtime configuration. The gateway endpoint permits only the required `GetObject` requests.
- Backend configuration enables public registration and connects to private MySQL. Vikunja file storage uses a dedicated private S3 bucket so uploaded attachments, avatars, backgrounds, and previews are shared across backend instances.
- L6 code adds checksum-verified CloudWatch Agent delivery for application/bootstrap/system logs, a private Logs VPC endpoint, a dashboard, two ASG CPU alarms, and two live-triggerable ALB 4xx alarms. API traffic has no public ALB bypass; Nginx access logs now include a request ID for diagnosis.
- Security groups remove SSH and broad internet egress, restrict traffic to tier subnet CIDRs, the regional S3 prefix list, and required ports. A read-only Boto3 audit and log diagnostics helper are included.
- These are repository changes only: AWS deployment, log arrival, live alarm transitions, and cost evidence remain unverified. An all-ref Gitleaks scan reported no leaks across 95 commits but could not extract a historical temporary Word lock file; see [L6 operations](docs/l6-operations.md).

S3 stores the frontend deployment bundle and cannot execute Nginx itself. Frontend instances download the bundle, install the pinned Nginx RPM locally, and start Nginx through systemd.

## Validation

- Terraform formatting and validation pass.
- Seeder unit tests pass.
- Frontend packaging and backend packaging have been tested locally.
- AWS deployment, instance replacement, and load testing have not been performed.
