param([string]$RunnerName = 'arti-windows-01', [string]$RunnerDirectory, [switch]$Drained,
    [string]$ConfigPath = (Join-Path $PSScriptRoot '../config/runners.json'))
& "$PSScriptRoot/../scripts/invoke-windows.ps1" -Action uninstall -RunnerName $RunnerName -RunnerDirectory $RunnerDirectory -Drained:$Drained -ConfigPath $ConfigPath
