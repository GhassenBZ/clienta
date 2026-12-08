param(
    [ValidateRange(1, 1440)]
    [int]$SinceMinutes = 30,
    [ValidateLength(1, 128)]
    [string]$RequestId
)

$ErrorActionPreference = "Stop"
$aws = Get-Command aws -ErrorAction SilentlyContinue
if (-not $aws) {
    throw "AWS CLI is required. Configure AWS Academy credentials before collecting diagnostics."
}

Write-Warning "Review the output and redact user identifiers or other sensitive data before sharing it."
$startTime = [DateTimeOffset]::UtcNow.AddMinutes(-$SinceMinutes).ToUnixTimeMilliseconds()
$frontendPattern = if ($RequestId) { "{ $.request_id = `"$RequestId`" }" } else { "{ $.status >= 400 }" }
$groups = @(
    @{ Name = "/clienta/vikunja/frontend"; Pattern = $frontendPattern },
    @{ Name = "/clienta/vikunja/backend"; Pattern = "ERROR ?FAILURE ?failed" }
)

foreach ($group in $groups) {
    Write-Output "=== $($group.Name) (last $SinceMinutes minutes) ==="
    $awsArgs = @(
        "logs", "filter-log-events",
        "--log-group-name", $group.Name,
        "--start-time", "$startTime",
        "--filter-pattern", $group.Pattern,
        "--limit", "25",
        "--region", "us-east-1",
        "--output", "json"
    )
    $response = & $aws.Source @awsArgs
    if ($LASTEXITCODE -ne 0) {
        throw "AWS CLI failed while reading $($group.Name). Check permissions and confirm the log group exists."
    }

    $result = ($response -join "`n") | ConvertFrom-Json
    if (-not $result.events -or $result.events.Count -eq 0) {
        Write-Output "No matching events."
        continue
    }
    foreach ($event in $result.events) {
        [pscustomobject]@{
            TimestampUtc = [DateTimeOffset]::FromUnixTimeMilliseconds([long]$event.timestamp).ToString("o")
            Stream       = $event.logStreamName
            Message      = $event.message.Trim()
        } | ConvertTo-Json -Compress
    }
}
