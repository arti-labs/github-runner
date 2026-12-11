param([ValidateSet('all','linux','windows')][string]$Platform = 'all', [switch]$Drained,
    [string]$ConfigPath = (Join-Path $PSScriptRoot '../config/runners.json'))
& "$PSScriptRoot/invoke-native.ps1" -Action start -Platform $Platform -Drained:$Drained -ConfigPath $ConfigPath
