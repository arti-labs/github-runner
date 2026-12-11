. "$PSScriptRoot/../scripts/common.ps1"
$c = Get-RunnerConfig
$temp = Join-Path ([IO.Path]::GetTempPath()) ("arti-config-" + [guid]::NewGuid() + '.json')
try {
    foreach ($case in 'desktop','count','checksum','account','root') {
        $bad = $c | ConvertTo-Json -Depth 10 | ConvertFrom-Json
        switch ($case) {
            desktop { $bad.windows.labels = @($bad.windows.labels | Where-Object { $_ -ne 'desktop' }) }
            count { $bad.linux.names = @('arti-linux-01') }
            checksum { $bad.windows.sha256 = 'invalid' }
            account { $bad.windows.account = 'LocalSystem' }
            root { $bad.linux.root = '/tmp' }
        }
        $bad | ConvertTo-Json -Depth 10 | Set-Content -LiteralPath $temp -Encoding utf8
        $rejected = $false
        try { Get-RunnerConfig $temp | Out-Null } catch { $rejected = $true }
        if (-not $rejected) { throw "Unsafe inventory accepted: $case" }
    }
    # Simulate the GitHub CLI: a busy, absent or failed query must block a stop.
    function gh {
        if ($script:scenario -eq 'failed') { $global:LASTEXITCODE = 1; return '{}' }
        $global:LASTEXITCODE = 0
        if ($script:scenario -eq 'missing') { return '[{"runners":[]}]' }
        if ($script:scenario -eq 'idle') { return '[{"runners":[{"name":"arti-windows-01","busy":false}]}]' }
        if ($script:scenario -eq 'duplicate') { return '[{"runners":[{"name":"arti-windows-01","busy":false},{"name":"arti-windows-01","busy":false}]}]' }
        return '[{"runners":[{"name":"arti-windows-01","busy":true}]}]'
    }
    foreach ($scenario in 'busy','missing','failed','duplicate') {
        $script:scenario = $scenario
        $rejected = $false
        try { Assert-GitHubRunnerIdle @('arti-windows-01') } catch { $rejected = $true }
        if (-not $rejected) { throw "Unsafe runner state accepted: $scenario" }
    }
    $script:scenario = 'idle'
    Assert-GitHubRunnerIdle @('arti-windows-01')
    $labels = @(Get-WindowsRunnerLabels $c 'custom,build')
    foreach ($required in $c.windows.labels) {
        if ($labels -notcontains $required) { throw "Required label removed: $required" }
    }
    if (@($labels | Where-Object { $_ -eq 'build' }).Count -ne 1) { throw 'Duplicate labels.' }
    foreach ($unsafe in 'docker','deploy','bad label') {
        $rejected = $false
        try { Get-WindowsRunnerLabels $c $unsafe | Out-Null } catch { $rejected = $true }
        if (-not $rejected) { throw "Unsafe Windows label accepted: $unsafe" }
    }
    Write-Host 'PowerShell safety guard tests passed.'
} finally {
    Remove-Item Function:\gh -ErrorAction SilentlyContinue
    Remove-Item -LiteralPath $temp -ErrorAction SilentlyContinue
}
