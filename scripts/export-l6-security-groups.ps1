param(
    [string]$Profile,
    [string]$Region = "us-east-1",
    [string]$VpcId,
    [string]$OutputPath
)

$ErrorActionPreference = "Stop"
$aws = Get-Command aws -ErrorAction SilentlyContinue
if (-not $aws) {
    throw "AWS CLI is required. Install it and configure AWS Academy credentials first."
}

if ([string]::IsNullOrWhiteSpace($VpcId)) {
    $terraform = Get-Command terraform -ErrorAction SilentlyContinue
    if (-not $terraform) {
        throw "Terraform is required to discover the VPC ID. Pass -VpcId to use an explicit VPC."
    }

    $infraDirectory = Join-Path (Split-Path -Parent $PSScriptRoot) "infra"
    $terraformArgs = @("-chdir=$infraDirectory", "output", "-raw", "vpc_id")
    $VpcId = (& $terraform.Source @terraformArgs | Out-String).Trim()
    if ($LASTEXITCODE -ne 0 -or [string]::IsNullOrWhiteSpace($VpcId)) {
        throw "Could not read the VPC ID from Terraform output. Apply the infrastructure or pass -VpcId."
    }
}

if ([string]::IsNullOrWhiteSpace($OutputPath)) {
    $stamp = Get-Date -Format "yyyyMMdd-HHmmss"
    $OutputPath = Join-Path $env:TEMP "vikunja-l6-security-groups-$stamp.json"
}
$OutputPath = [System.IO.Path]::GetFullPath($OutputPath)
$outputDirectory = Split-Path -Parent $OutputPath
if (-not (Test-Path -LiteralPath $outputDirectory)) {
    New-Item -ItemType Directory -Path $outputDirectory -Force | Out-Null
}

$awsArgs = @()
if (-not [string]::IsNullOrWhiteSpace($Profile)) {
    $awsArgs += @("--profile", $Profile)
}
$awsArgs += @(
    "ec2", "describe-security-groups",
    "--region", $Region,
    "--filters", "Name=vpc-id,Values=$VpcId", "Name=tag:Project,Values=vikunja",
    "--query", "SecurityGroups[].{Name:GroupName,Description:Description,Ingress:IpPermissions,Egress:IpPermissionsEgress}",
    "--output", "json"
)

$awsOutput = & $aws.Source @awsArgs
if ($LASTEXITCODE -ne 0) {
    throw "AWS CLI could not describe the project security groups. Check the VPC ID and ec2:DescribeSecurityGroups permission."
}

$groups = ($awsOutput -join "`n") | ConvertFrom-Json
if (-not $groups -or @($groups).Count -eq 0) {
    throw "No Project=vikunja security groups were found in VPC $VpcId."
}

$json = $groups | ConvertTo-Json -Depth 20
Set-Content -LiteralPath $OutputPath -Value $json -Encoding UTF8
Write-Output "Exported $(@($groups).Count) security groups to: $OutputPath"
$json
