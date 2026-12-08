param(
    [Parameter(Mandatory = $true)]
    [string]$AlbDnsName,
    [ValidateRange(120, 900)]
    [int]$TimeoutSeconds = 600
)

$ErrorActionPreference = "Stop"
$aws = Get-Command aws -ErrorAction SilentlyContinue
if (-not $aws) {
    throw "AWS CLI is required to observe alarm transitions. Configure AWS Academy credentials first."
}

$alarmNames = @(
    "vikunja-public-alb-target-4xx",
    "vikunja-internal-alb-target-4xx"
)

function Get-L6AlarmStates {
    $awsOutput = & $aws.Source cloudwatch describe-alarms `
        --alarm-names $alarmNames `
        --region us-east-1 `
        --output json
    if ($LASTEXITCODE -ne 0) {
        throw "AWS CLI could not read the L6 alarms. Check CloudWatch permissions and confirm Terraform was applied."
    }

    $response = ($awsOutput -join "`n") | ConvertFrom-Json
    $states = @{}
    foreach ($alarm in $response.MetricAlarms) {
        $states[$alarm.AlarmName] = $alarm.StateValue
    }
    if ($states.Count -ne $alarmNames.Count) {
        throw "One or both ALB 4xx alarms are missing. Apply the L6 Terraform changes first."
    }
    return $states
}

$deadline = [DateTimeOffset]::UtcNow.AddSeconds($TimeoutSeconds)
$ready = $false
while ([DateTimeOffset]::UtcNow -lt $deadline) {
    $initialStates = Get-L6AlarmStates
    if (($alarmNames | Where-Object { $initialStates[$_] -eq "ALARM" }).Count -gt 0) {
        throw "An ALB 4xx alarm is already in ALARM; wait for recovery to OK before starting a fresh demonstration."
    }
    if (($alarmNames | Where-Object { $initialStates[$_] -ne "OK" }).Count -eq 0) {
        $ready = $true
        break
    }
    Start-Sleep -Seconds 15
}
if (-not $ready) {
    throw "Both ALB 4xx alarms did not reach OK before the $TimeoutSeconds-second readiness timeout."
}

Add-Type -AssemblyName System.Net.Http
$client = [System.Net.Http.HttpClient]::new()
try {
    $probeUri = "http://$AlbDnsName/api/v1/l6-demo-trigger-not-found"
    $response = $client.GetAsync($probeUri).GetAwaiter().GetResult()
    try {
        $statusCode = [int]$response.StatusCode
    }
    finally {
        $response.Dispose()
    }
}
finally {
    $client.Dispose()
}

if ($statusCode -lt 400 -or $statusCode -ge 500) {
    throw "The probe returned HTTP $statusCode instead of a 4xx. No 4xx alarm demonstration was triggered."
}
Write-Output "The API probe returned HTTP $statusCode; waiting for public and internal ALB alarms to enter ALARM."

$deadline = [DateTimeOffset]::UtcNow.AddSeconds($TimeoutSeconds)
$alarmObserved = $false
while ([DateTimeOffset]::UtcNow -lt $deadline) {
    $states = Get-L6AlarmStates
    if (($alarmNames | Where-Object { $states[$_] -ne "ALARM" }).Count -eq 0) {
        $alarmObserved = $true
        break
    }
    Start-Sleep -Seconds 15
}
if (-not $alarmObserved) {
    throw "Both ALB alarms did not enter ALARM within $TimeoutSeconds seconds. Check CloudWatch metrics and log the returned probe status."
}
Write-Output "Both ALB 4xx alarms entered ALARM."

$deadline = [DateTimeOffset]::UtcNow.AddSeconds($TimeoutSeconds)
$recovered = $false
while ([DateTimeOffset]::UtcNow -lt $deadline) {
    $states = Get-L6AlarmStates
    if (($alarmNames | Where-Object { $states[$_] -ne "OK" }).Count -eq 0) {
        $recovered = $true
        break
    }
    Start-Sleep -Seconds 15
}
if (-not $recovered) {
    throw "The alarms did not recover to OK within $TimeoutSeconds seconds. Check the CloudWatch alarm history."
}
Write-Output "Both alarms recovered to OK. No SSH or instance access was used."
