#Requires -RunAsAdministrator
param(
    [Parameter(Mandatory)][ValidateSet('start','stop','restart','status','uninstall')][string]$Action,
    [string]$RunnerName = 'arti-windows-01', [string]$RunnerDirectory,
    [switch]$Drained,
    [string]$ConfigPath = (Join-Path $PSScriptRoot '../config/runners.json')
)
. "$PSScriptRoot/common.ps1"
$c = Get-RunnerConfig $ConfigPath
if ($c.windows.names -notcontains $RunnerName) { throw 'Runner not in inventory.' }
if (-not $RunnerDirectory) { $RunnerDirectory = Join-Path $c.windows.root $RunnerName }
$name = Get-NativeServiceName $RunnerDirectory
if ($name -ne "actions.runner.arti-labs.$RunnerName") { throw 'Runner/service mismatch.' }
if ($Action -in 'stop','restart','uninstall') {
    if (-not $Drained) { throw 'Drain scheduling first and pass -Drained.' }
    Assert-GitHubRunnerIdle @($RunnerName)
}
switch ($Action) {
    start { Start-Service $name }
    stop { Stop-Service $name }
    restart { Restart-Service $name }
    status { Get-Service $name | Select-Object Name,Status,StartType }
    uninstall {
        $secureToken = Read-Host 'GitHub removal token' -AsSecureString
        $token = [System.Net.NetworkCredential]::new('', $secureToken).Password
        if (-not $token) { throw 'Empty removal token.' }
        Push-Location $RunnerDirectory
        try {
            Stop-Service $name
            & .\config.cmd remove --token $token
            if ($LASTEXITCODE -ne 0) { throw 'Removal failed; directory and credentials retained for inspection.' }
            Write-Host 'Registration removed. Directory retained.'
        } finally {
            Pop-Location
            Remove-Variable token,secureToken -ErrorAction SilentlyContinue
        }
    }
}
