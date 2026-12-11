# Exercise status aggregation with mocks only; never invoke SSH or service cmdlets.
. "$PSScriptRoot/../scripts/common.ps1"
$script:visited = [System.Collections.Generic.List[string]]::new()
function Get-NativeServiceName {
    param([string]$RunnerDirectory)
    if ($RunnerDirectory -match 'arti-windows-01$') { throw 'Missing metadata fixture.' }
    return 'actions.runner.arti-labs.arti-windows-02'
}
function Get-Service {
    param([string]$Name, [string]$ErrorAction)
    $script:visited.Add($Name)
    [pscustomobject]@{ Name=$Name; Status='Running'; StartType='Automatic' }
}
function ssh {
    $script:visited.Add(($args -join ' '))
    $global:LASTEXITCODE = 0
}
$content = Get-Content "$PSScriptRoot/../scripts/invoke-native.ps1" -Raw
# The controller is evaluated with test doubles, without its elevation/import directives.
$content = $content.Replace('#Requires -RunAsAdministrator','')
$content = $content.Replace('. "$PSScriptRoot/common.ps1"','')
$controller = [scriptblock]::Create($content)
$failure = ''
try { & $controller -Action status -ConfigPath "$PSScriptRoot/../config/runners.json" | Out-Null }
catch { $failure = $_.Exception.Message }
if ($failure -notmatch 'arti-windows-01 metadata unavailable') { throw 'Missing metadata was not reported.' }
foreach ($expected in 'arti-linux-01','arti-linux-02','arti-windows-02') {
    if (-not @($script:visited | Where-Object { $_ -match $expected }).Count) { throw "Status skipped $expected" }
}
Write-Host 'Status aggregation regression passed with mocked SSH/services.'
