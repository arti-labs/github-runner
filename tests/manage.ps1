# Runs manage.ps1 against fake GitHub, installer and SSH. Changes nothing on the machine. pwsh tests/manage.ps1
$ErrorActionPreference = 'Stop'
$repo = Split-Path $PSScriptRoot
foreach ($file in Get-ChildItem $repo -Recurse -Filter *.ps1) {
    $errors = $null
    [void][Management.Automation.Language.Parser]::ParseFile($file.FullName, [ref]$null, [ref]$errors)
    if ($errors) { throw "$($file.Name): $($errors[0])" }
}
$script:count = 0
function Check($what, $ok) { if (-not $ok) { throw "FAILED: $what" }; $script:count++ }
function Fails($what, $pattern, [scriptblock]$code) {
    $message = ''; try { & $code | Out-Null } catch { $message = $_.Exception.Message }
    Check "$what (got: $message)" ($message -match $pattern)
}

. (Join-Path $repo 'manage.ps1') -Action list -Prefix wbm
$config = Get-Content (Join-Path $repo 'config/runners.json') -Raw | ConvertFrom-Json

$r = Resolve-Request $config wbm ubuntu build wbm-linux-01 ''
Check 'ubuntu build labels' (($r.Labels -join ',') -eq 'wbm-media,native,ci,integration,build,docker,deploy,ci-server,wbm-linux-01' -and $r.Org -eq 'wbm-media')
$r = Resolve-Request $config arti windows build arti-windows-01 ''
Check 'windows build labels' (($r.Labels -join ',') -eq 'arti-labs,native,ci,build,ci-server,desktop,arti-windows-01')
$r = Resolve-Request $config wbm windows deploy wbm-web-server 'web-server'
Check 'deploy labels only' (($r.Labels -join ',') -eq 'web-server,wbm-web-server')
Fails 'other prefix' 'must start with' { Resolve-Request $config wbm ubuntu build arti-linux-01 '' }
Fails 'injection in name' 'lowercase' { Resolve-Request $config wbm ubuntu build 'wbm-a;id' '' }
Fails 'injection in label' 'Invalid label' { Resolve-Request $config wbm ubuntu build wbm-linux-01 'a$(id)' }
Fails 'deploy without label' 'own label' { Resolve-Request $config wbm windows deploy wbm-web '' }
Fails 'deploy with build label' 'cannot carry' { Resolve-Request $config wbm windows deploy wbm-web 'web-server,ci-server' }
Fails 'deploy on ubuntu' 'for Windows' { Resolve-Request $config wbm ubuntu deploy wbm-web web-server }
Fails 'docker on windows build' 'cannot use Docker' { Resolve-Request $config wbm windows build wbm-win docker }

function New-Runner($name, $os, $status, $busy, $labels) {
    [pscustomobject]@{ name = $name; status = $status; busy = $busy; labels = @(
        @('self-hosted', $os, 'X64' | ForEach-Object { [pscustomobject]@{ name = $_; type = 'read-only' } }) +
        @(@($labels) + $name | ForEach-Object { [pscustomobject]@{ name = $_; type = 'custom' } })) }
}
# Fakes replace the functions that reach outside
$script:calls = @(); $script:state = @()
function Invoke-GitHub([string]$Method, [string]$Path) {
    $script:calls += "$Method $Path"
    if ($Method -eq 'POST') { return [pscustomobject]@{ token = 'SHORT' } }
    [pscustomobject]@{ runners = @($script:state) }
}
function Invoke-Ubuntu([string[]]$Arguments, [string]$Token = '') {
    $script:calls += "ubuntu $($Arguments -join ' ') token=$Token"
    if ($Arguments[0] -eq 'create') { $script:state += New-Runner $Arguments[2] Linux online $false ($Arguments[3] -split ',') }
    if ($Arguments[0] -eq 'remove') { $script:state = @($script:state | Where-Object { $_.name -ne $Arguments[2] }) }
}
$Os = 'ubuntu'; $Kind = 'build'; $Labels = ''; $Action = 'create'; $Name = 'wbm-linux-01'
Invoke-Main 6>$null
Check 'created over SSH with a short-lived token' (@($script:calls | Where-Object { $_ -like 'ubuntu create wbm-media wbm-linux-01 wbm-media,native,*,wbm-linux-01 2.* token=SHORT' }).Count -eq 1)
Fails 'duplicate' 'already exists' { Invoke-Main }
$Action = 'remove'
Fails 'last runner with these labels' 'Create its replacement' { Invoke-Main }
Check 'refused before touching the machine' (-not @($script:calls | Where-Object { $_ -like 'ubuntu remove*' }))
$build = @('wbm-media') + $config.linux.labels
$script:state += New-Runner wbm-linux-02 Linux offline $false $build
Fails 'offline replacement does not count' 'Create its replacement' { Invoke-Main }
$script:state[1].status = 'online'; $script:state[0].busy = $true
Fails 'busy' 'running a job' { Invoke-Main }
$script:state[0].busy = $false; $Os = 'windows'
Fails 'wrong machine' 'does not run on windows' { Invoke-Main }
$Os = 'ubuntu'
Invoke-Main 6>$null
Check 'removed' (@($script:state).Count -eq 1 -and $script:state[0].name -eq 'wbm-linux-02')
$AllowLabelLoss = $true; $Name = 'wbm-linux-02'
Invoke-Main 6>$null
Check 'removed on explicit request' (-not @($script:state))
$Prefix = 'other'
Fails 'unknown organization' 'Unknown organization' { Invoke-Main }
"manage.ps1: $script:count checks passed"
