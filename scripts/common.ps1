Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'
function Get-RunnerConfig {
    param([string]$ConfigPath = (Join-Path $PSScriptRoot '../config/runners.json'))
    $c = Get-Content -LiteralPath $ConfigPath -Raw | ConvertFrom-Json
    if ($c.schemaVersion -ne 1) { throw 'Unsupported inventory schema.' }
    foreach ($os in 'linux','windows') {
        if (@($c.$os.names).Count -ne 2 -or @($c.$os.names | Select-Object -Unique).Count -ne 2) { throw "Expected two unique $os runners." }
        foreach ($name in $c.$os.names) {
            if ($name -notmatch "^arti-$os-0[12]$") { throw "Invalid runner name: $name" }
        }
        foreach ($label in 'arti-labs','native','ci','build','ci-server') {
            if ($c.$os.labels -notcontains $label) { throw "Missing $os label: $label" }
        }
        if ($c.$os.sha256 -notmatch '^[a-fA-F0-9]{64}$') { throw "Invalid $os checksum." }
    }
    if ($c.windows.labels -notcontains 'desktop') { throw 'Windows desktop label is mandatory.' }
    if ($c.runnerVersion -notmatch '^\d+\.\d+\.\d+$') { throw 'Invalid runner version.' }
    if ($c.githubUrl -ne 'https://github.com/arti-labs' -or $c.runnerGroup -ne 'Default') { throw 'Unexpected organization or runner group.' }
    if ($c.windows.account -ne 'NT AUTHORITY\NETWORK SERVICE' -or $c.linux.account -ne 'arti-runner') { throw 'Unexpected service account.' }
    if ($c.windows.root -ne 'D:\actions-runner' -or $c.linux.root -ne '/opt/arti-labs/runners') { throw 'Unexpected runner root.' }
    foreach ($label in 'integration','docker','deploy') {
        if ($c.linux.labels -notcontains $label) { throw "Missing Linux capability label: $label" }
    }
    foreach ($os in 'linux','windows') {
        foreach ($label in $c.$os.labels) {
            if ($label -notmatch '^[a-zA-Z0-9_-]+$') { throw 'Invalid inventory label.' }
        }
    }
    return $c
}
function Get-NativeServiceName {
    param([string]$RunnerDirectory)
    $name = (Get-Content -LiteralPath (Join-Path $RunnerDirectory '.service') -Raw).Trim()
    if ($name -notmatch '^actions\.runner\.arti-labs\.arti-windows-0[12]$') { throw 'Unexpected runner service identity.' }
    return $name
}
function Assert-RunnerService {
    param([string]$RunnerDirectory, [string]$RunnerName, [string]$Account, [string[]]$Labels)
    $registration = Get-Content -LiteralPath (Join-Path $RunnerDirectory '.runner') -Raw | ConvertFrom-Json
    if ($registration.agentName -ne $RunnerName -or $registration.gitHubUrl.TrimEnd('/') -ne 'https://github.com/arti-labs') {
        throw 'Existing registration does not match the requested runner.'
    }
    if (-not (Test-Path -LiteralPath (Join-Path $RunnerDirectory '.credentials'))) { throw 'Runner credentials missing.' }
    $serviceName = Get-NativeServiceName $RunnerDirectory
    if ($serviceName -ne "actions.runner.arti-labs.$RunnerName") { throw 'Service name does not match runner.' }
    $svc = Get-CimInstance Win32_Service | Where-Object Name -eq $serviceName
    if (-not $svc -or ($svc.StartName -replace '\s','') -ne ($Account -replace '\s','') -or $svc.StartMode -ne 'Auto' -or $svc.State -ne 'Running') {
        throw 'Runner service must be Running, Auto, and use the configured service account.'
    }
    # GitHub is authoritative for labels; local .runner metadata does not contain them.
    Write-Host "Local service verified: $RunnerName. Verify GitHub labels: $($Labels -join ',')"
    return $svc
}

function Assert-GitHubRunnerIdle {
    param([string[]]$Names)
    $raw = & gh api --paginate --slurp 'orgs/arti-labs/actions/runners?per_page=100'
    if ($LASTEXITCODE -ne 0) { throw 'GitHub state check failed. No services changed.' }
    $runners = @($raw | ConvertFrom-Json | ForEach-Object { $_.runners })
    foreach ($runnerName in $Names) {
        $match = @($runners | Where-Object name -eq $runnerName)
        if ($match.Count -ne 1 -or $match[0].busy -ne $false) {
            throw "Runner missing, ambiguous, busy or invalid: $runnerName. No services changed."
        }
    }
}

function Get-WindowsRunnerLabels {
    param($Config, [string]$AdditionalLabels = '')
    $labels = @(@($Config.windows.labels) + @($AdditionalLabels -split ',' | ForEach-Object { $_.Trim() } | Where-Object { $_ }) | Select-Object -Unique)
    foreach ($label in $labels) {
        if ($label -notmatch '^[a-zA-Z0-9_-]+$') { throw "Invalid label: $label" }
        if ($label -in 'docker','deploy') { throw 'Windows CI runners cannot advertise Docker or deployment access.' }
    }
    if ($labels -notcontains 'desktop') { throw 'desktop is mandatory.' }
    return $labels
}
