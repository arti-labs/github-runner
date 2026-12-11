#Requires -RunAsAdministrator
param(
    [Parameter(Mandatory)][ValidateSet('start','stop','restart','status')][string]$Action,
    [ValidateSet('all','linux','windows')][string]$Platform = 'all',
    [switch]$Drained,
    [string]$ConfigPath = (Join-Path $PSScriptRoot '../config/runners.json')
)
. "$PSScriptRoot/common.ps1"
$c = Get-RunnerConfig $ConfigPath
$selected = @()
if ($Platform -ne 'windows') { $selected += $c.linux.names }
if ($Platform -ne 'linux') { $selected += $c.windows.names }
if ($Action -in 'stop','restart') {
    if (-not $Drained) { throw 'Drain scheduling and verify Idle first, then pass -Drained.' }
    Assert-GitHubRunnerIdle $selected
}
$services = @{}
$statusErrors = @()
if ($Platform -ne 'linux') {
    foreach ($name in $c.windows.names) {
        try {
            $svc = Get-NativeServiceName (Join-Path $c.windows.root $name)
            if ($svc -ne "actions.runner.arti-labs.$name") { throw 'Inventory/service mismatch.' }
            $services[$name] = $svc
            if ($Action -ne 'status') { Get-Service -Name $svc -ErrorAction Stop | Out-Null }
        } catch {
            if ($Action -eq 'status') { $statusErrors += "$name metadata unavailable: $_" }
            else { throw }
        }
    }
}
if ($Platform -ne 'windows') {
    if ($c.linux.sshHost -notmatch '^[a-zA-Z0-9][a-zA-Z0-9_.-]*$') { throw 'Invalid SSH alias.' }
    foreach ($name in $c.linux.names) {
        $svc = "actions.runner.arti-labs.$name.service"
        if ($Action -eq 'status') {
            & ssh -o BatchMode=yes -o ConnectTimeout=10 $c.linux.sshHost systemctl status --no-pager $svc
        } else {
            & ssh -t -o BatchMode=yes -o ConnectTimeout=10 $c.linux.sshHost sudo systemctl $Action $svc
        }
        if ($LASTEXITCODE -ne 0) {
            if ($Action -eq 'status') { $statusErrors += "$name is inactive, missing or unreachable (exit $LASTEXITCODE)" }
            else { throw "Linux $Action failed for $name; earlier operations may have completed." }
        }
    }
}
foreach ($name in $services.Keys) {
    $svc = $services[$name]
    switch ($Action) {
        start { Start-Service -Name $svc }
        stop { Stop-Service -Name $svc }
        restart { Restart-Service -Name $svc }
        status {
            try { Get-Service -Name $svc -ErrorAction Stop | Select-Object Name,Status,StartType }
            catch { $statusErrors += "$name service unavailable: $_" }
        }
    }
}

if ($statusErrors.Count) { throw ($statusErrors -join [Environment]::NewLine) }
