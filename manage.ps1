# Entry point of the "Quan ly runner" workflow: validates the request, asks GitHub for a short-lived token and runs the
# installer here (Windows) or over SSH (Ubuntu). ASCII only: Windows PowerShell 5.
# Results are printed as annotations, because the logs of a run cannot be read from a Claude cloud session.
param(
    [Parameter(Mandatory)][ValidateSet('list', 'create', 'remove')][string]$Action,
    [Parameter(Mandatory)][string]$Prefix,
    [ValidateSet('ubuntu', 'windows')][string]$Os = 'ubuntu',
    [ValidateSet('build', 'deploy')][string]$Kind = 'build',
    [string]$Name = '',
    [string]$Labels = '',
    [switch]$AllowLabelLoss,
    [string]$SshFolder = 'D:\actions-runner\quan-tri-ssh'
)
$ErrorActionPreference = 'Stop'

function Write-Note([string]$Level, [string[]]$Lines) {
    $text = ($Lines -join "`n").Replace('%', '%25').Replace("`r", '').Replace("`n", '%0A')
    Write-Host "::$Level title=Runner::$text"
}

function Resolve-Request($Config, [string]$Prefix, [string]$Os, [string]$Kind, [string]$Name, [string]$Labels) {
    $org = $Config.organizations.$Prefix
    if ($Name -cnotmatch '^[a-z][a-z0-9]*(-[a-z0-9]+)+$' -or $Name.Length -gt 40) { throw 'The name needs lowercase letters, digits and dashes, at most 40.' }
    if (-not $Name.StartsWith("$Prefix-", [StringComparison]::Ordinal)) { throw "The name must start with $Prefix-." }
    $extra = @($Labels -split ',' | ForEach-Object { $_.Trim() } | Where-Object { $_ })
    foreach ($label in $extra) { if ($label -notmatch '^[A-Za-z0-9_-]+$') { throw "Invalid label: $label" } }
    if ($Kind -eq 'deploy') {
        if ($Os -ne 'windows') { throw 'Deploy runners are for Windows; the Ubuntu ones already carry the deploy label.' }
        if (-not $extra) { throw 'A deploy runner needs its own label, for example web-server.' }
        # A deploy runner has full control of the machine: ordinary build jobs must never land on it
        foreach ($label in $extra) { if ($label -in $Config.windows.labels -or $label -eq $org) { throw "A deploy runner cannot carry the build label $label." } }
        $all = @($extra) + $Name
    } else {
        if ($Os -eq 'windows') {
            foreach ($label in $extra) { if ($label -in 'docker', 'deploy') { throw 'Windows build runners cannot use Docker or deploy.' } }
        }
        $platform = if ($Os -eq 'windows') { 'windows' } else { 'linux' }
        $all = @($org) + @($Config.$platform.labels) + $extra + $Name
    }
    [pscustomobject]@{ Org = $org; Labels = @($all | Select-Object -Unique) }
}

# Custom labels that no other online runner would cover once this one is gone
function Get-LostLabels($Runners, $Target) {
    $needed = @($Target.labels | Where-Object { $_.type -eq 'custom' -and $_.name -ne $Target.name } | ForEach-Object { $_.name })
    $needed = @($needed) + @($Target.labels | Where-Object { $_.type -ne 'custom' } | ForEach-Object { $_.name })
    foreach ($other in @($Runners | Where-Object { $_.name -ne $Target.name -and $_.status -eq 'online' })) {
        $has = @($other.labels | ForEach-Object { $_.name })
        # One runner has to carry all of them: a job asks for several labels at once
        if (-not @($needed | Where-Object { $has -notcontains $_ })) { return @() }
    }
    return $needed
}

function Invoke-GitHub([string]$Method, [string]$Path) {
    try {
        Invoke-RestMethod -Method $Method -Uri "https://api.github.com/orgs/$org/actions/runners$Path" -Headers @{
            Authorization = "Bearer $env:ORG_TOKEN"; Accept = 'application/vnd.github+json'; 'X-GitHub-Api-Version' = '2022-11-28'; 'User-Agent' = 'runner-admin'
        }
    } catch {
        throw "GitHub refused $Method runners$Path of ${org}: $($_.Exception.Message) Check the secret RUNNER_TOKEN_$($Prefix.ToUpper()) and its expiry."
    }
}
function Get-Runners {
    $page = 1; $all = @()
    do { $r = Invoke-GitHub GET "?per_page=100&page=$page"; $all += @($r.runners); $page++ } while (@($r.runners).Count -eq 100)
    return $all
}
function Get-ShortToken([string]$Kind) {
    $t = (Invoke-GitHub POST "/$Kind").token
    if (-not $t) { throw 'GitHub returned no token.' }
    Write-Host "::add-mask::$t"
    return $t
}

# ssh writes progress to standard error, which Windows PowerShell 5 would turn into an exception
function Invoke-Ubuntu([string[]]$Arguments, [string]$Token = '') {
    $ErrorActionPreference = 'Continue'
    $ssh = Join-Path $SshFolder 'config'
    if (-not (Test-Path -LiteralPath $ssh)) { throw 'Ubuntu is not connected: run setup.ps1 with -Ubuntu.' }
    $remote = "/tmp/runner-$([guid]::NewGuid().ToString('N')).sh"
    & scp.exe -q -F $ssh -o BatchMode=yes (Join-Path $PSScriptRoot 'linux/runner.sh') "runner-ubuntu:$remote" 2>&1 | ForEach-Object { "$_" }
    if ($LASTEXITCODE -ne 0) { throw 'Could not reach Ubuntu over SSH.' }
    $command = "sudo -n bash $remote $($Arguments -join ' '); code=`$?; rm -f $remote; exit `$code"
    $output = @($Token | & ssh.exe -F $ssh -o BatchMode=yes -o ServerAliveInterval=30 runner-ubuntu $command 2>&1 | ForEach-Object { "$_" })
    $code = $LASTEXITCODE
    $output | ForEach-Object { Write-Host $_ }
    if ($code -ne 0) { throw "Ubuntu: $(($output | Select-Object -Last 15) -join "`n")" }
    return $output
}
function Format-Runner($r) {
    "$($r.name) | $($r.status)$(if ($r.busy) { ', busy' }) | $(($r.labels | ForEach-Object { $_.name }) -join ',')"
}

function Invoke-Main {
    [Net.ServicePointManager]::SecurityProtocol = [Net.ServicePointManager]::SecurityProtocol -bor [Net.SecurityProtocolType]::Tls12
    $config = Get-Content -LiteralPath (Join-Path $PSScriptRoot 'config/runners.json') -Raw | ConvertFrom-Json
    $org = $config.organizations.$Prefix
    if (-not $org) { throw "Unknown organization prefix: $Prefix" }

    if ($Action -eq 'list') {
        # Each part reports on its own: one missing key or an unreachable machine must not hide the rest
        $parts = [ordered]@{
            "GitHub $org"  = { Get-Runners | ForEach-Object { Format-Runner $_ } }
            'This Windows' = { & (Join-Path $PSScriptRoot 'windows/runner.ps1') -Action list }
            'Ubuntu'       = { Invoke-Ubuntu @('list') }
        }
        foreach ($part in $parts.Keys) {
            try { $lines = @(& $parts[$part]); Write-Note notice (@("${part}:") + $(if ($lines) { $lines } else { '(none)' })) }
            catch { Write-Note warning "${part}: $($_.Exception.Message)" }
        }
        return
    }

    $request = Resolve-Request $config $Prefix $Os $Kind $Name $Labels
    $runners = @(Get-Runners)
    $target = @($runners | Where-Object { $_.name -eq $Name })

    if ($Action -eq 'create') {
        if ($target) { throw "$Name already exists in $org." }
        $token = Get-ShortToken 'registration-token'
        $list = $request.Labels -join ','
        $version = $config.runnerVersion; $sha = $config.$(if ($Os -eq 'windows') { 'windows' } else { 'linux' }).sha256
        if ($Os -eq 'windows') {
            $env:RUNNER_TOKEN = $token
            try { & (Join-Path $PSScriptRoot 'windows/runner.ps1') -Action create -Org $org -Name $Name -Labels $list -Version $version -Sha256 $sha -Deploy:($Kind -eq 'deploy') | Out-Host }
            finally { Remove-Item Env:RUNNER_TOKEN }
        } else {
            Invoke-Ubuntu @('create', $org, $Name, $list, $version, $sha) $token | Out-Null
        }
        # The installer succeeding is not enough: GitHub has to see the runner online with every label
        for ($i = 0; $i -lt 12; $i++) {
            $seen = @(Get-Runners | Where-Object { $_.name -eq $Name -and $_.status -eq 'online' })
            if ($seen) { break }
            Start-Sleep -Seconds 5
        }
        if (-not $seen) { throw "$Name was installed but GitHub does not see it online after a minute." }
        $has = @($seen[0].labels | ForEach-Object { $_.name })
        $missing = @($request.Labels | Where-Object { $has -notcontains $_ })
        if ($missing) { throw "$Name is online but lacks labels: $($missing -join ',')" }
        Write-Note notice @("Created in ${org}:", (Format-Runner $seen[0]))
        return
    }

    if (-not $target) { throw "$Name does not exist in $org." }
    if ($target[0].busy) { throw "$Name is running a job. Try again when it is idle." }
    $onWindows = @($target[0].labels | ForEach-Object { $_.name }) -contains 'Windows'
    if ($onWindows -ne ($Os -eq 'windows')) { throw "$Name does not run on $Os." }
    $lost = @(Get-LostLabels $runners $target[0])
    if ($lost -and -not $AllowLabelLoss) { throw "No other online runner covers all labels of ${Name}: $($lost -join ','). Create its replacement first." }
    $token = Get-ShortToken 'remove-token'
    if ($Os -eq 'windows') {
        $env:RUNNER_TOKEN = $token
        try { & (Join-Path $PSScriptRoot 'windows/runner.ps1') -Action remove -Org $org -Name $Name | Out-Host }
        finally { Remove-Item Env:RUNNER_TOKEN }
    } else {
        Invoke-Ubuntu @('remove', $org, $Name) $token | Out-Null
    }
    if (@(Get-Runners | Where-Object { $_.name -eq $Name })) { throw "$Name is still listed on GitHub." }
    Write-Note notice "Removed $Name from $org."
}

# Tests dot-source this file for the functions only
if ($MyInvocation.InvocationName -ne '.') {
    try { Invoke-Main; exit 0 } catch { Write-Note error $_.Exception.Message; exit 1 }
}
