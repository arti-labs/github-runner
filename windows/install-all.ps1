#Requires -RunAsAdministrator
param([string]$ConfigPath = (Join-Path $PSScriptRoot '../config/runners.json'))
. "$PSScriptRoot/../scripts/common.ps1"
$c = Get-RunnerConfig $ConfigPath
foreach ($name in $c.windows.names) {
    & "$PSScriptRoot/install.ps1" -RunnerName $name -ConfigPath $ConfigPath
}
