param(
    [string]$Profile,
    [string]$Region = "us-east-1",
    [string]$VpcId,
    [string]$OutputPath
)

$ErrorActionPreference = "Stop"
$python = Get-Command python -ErrorAction SilentlyContinue
if (-not $python) {
    throw "Python is required. Install Python and ensure 'python' is available in PATH."
}

$auditScript = Join-Path $PSScriptRoot "audit_l6.py"
$requirementsFile = Join-Path $PSScriptRoot "requirements-ops.txt"
$importCheck = & $python.Source -c "import boto3" 2>&1
if ($LASTEXITCODE -ne 0) {
    throw "Boto3 is missing. Install it with: python -m pip install -r `"$requirementsFile`""
}

if ([string]::IsNullOrWhiteSpace($OutputPath)) {
    $stamp = Get-Date -Format "yyyyMMdd-HHmmss"
    $OutputPath = Join-Path $env:TEMP "vikunja-l6-audit-$stamp.json"
}
$OutputPath = [System.IO.Path]::GetFullPath($OutputPath)
$outputDirectory = Split-Path -Parent $OutputPath
if (-not (Test-Path -LiteralPath $outputDirectory)) {
    New-Item -ItemType Directory -Path $outputDirectory -Force | Out-Null
}

$pythonArgs = @($auditScript, "--region", $Region, "--output", $OutputPath)
if (-not [string]::IsNullOrWhiteSpace($Profile)) {
    $pythonArgs += @("--profile", $Profile)
}
if (-not [string]::IsNullOrWhiteSpace($VpcId)) {
    $pythonArgs += @("--vpc-id", $VpcId)
}

& $python.Source @pythonArgs
$auditExitCode = $LASTEXITCODE
if ($auditExitCode -eq 2) {
    throw "The L6 audit could not complete. Check the AWS credentials and read-only permissions."
}
if (-not (Test-Path -LiteralPath $OutputPath)) {
    throw "The audit did not create its report at $OutputPath."
}

$report = Get-Content -LiteralPath $OutputPath -Raw | ConvertFrom-Json
Write-Output "Audit exit code: $auditExitCode"
Write-Output "Report saved to: $OutputPath"
if ($auditExitCode -eq 1) {
    Write-Warning "The audit completed with findings. Review the report before treating the checks as passed."
}
$report | ConvertTo-Json -Depth 10
