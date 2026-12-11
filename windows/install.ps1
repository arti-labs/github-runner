#Requires -RunAsAdministrator
param(
    [string]$RunnerName = 'arti-windows-01',
    [string]$RunnerDirectory,
    [string]$RunnerVersion,
    [ValidatePattern('^[a-fA-F0-9]{64}$')][string]$ExpectedSha256,
    [string]$RunnerLabels = '',
    [string]$ConfigPath = (Join-Path $PSScriptRoot '../config/runners.json')
)
. "$PSScriptRoot/../scripts/common.ps1"
$c = Get-RunnerConfig $ConfigPath
if ($c.windows.names -notcontains $RunnerName) { throw 'Runner is not in the inventory.' }
if (-not $RunnerVersion) { $RunnerVersion = $c.runnerVersion }
if ($RunnerVersion -notmatch '^\d+\.\d+\.\d+$') { throw 'Invalid runner version.' }
if (-not $ExpectedSha256) {
    if ($RunnerVersion -ne $c.runnerVersion) { throw 'A version override requires its official SHA256.' }
    $ExpectedSha256 = $c.windows.sha256
}
$labels = @(Get-WindowsRunnerLabels $c $RunnerLabels)
if (-not $RunnerDirectory) { $RunnerDirectory = Join-Path $c.windows.root $RunnerName }
$RunnerDirectory = [IO.Path]::GetFullPath($RunnerDirectory)
if (Test-Path -LiteralPath (Join-Path $RunnerDirectory '.runner')) {
    Assert-RunnerService $RunnerDirectory $RunnerName $c.windows.account $labels
    return
}
if ((Test-Path -LiteralPath $RunnerDirectory) -and @(Get-ChildItem -LiteralPath $RunnerDirectory -Force).Count) {
    throw 'Non-empty runner directory. Inspect partial installation; no files were overwritten.'
}
& "$PSScriptRoot/preflight.ps1"
$tmp = Join-Path ([IO.Path]::GetTempPath()) ("arti-runner-" + [guid]::NewGuid())
New-Item -ItemType Directory -Path $tmp | Out-Null
try {
    $archive = Join-Path $tmp 'runner.zip'
    Invoke-WebRequest -Uri "https://github.com/actions/runner/releases/download/v$RunnerVersion/actions-runner-win-x64-$RunnerVersion.zip" -OutFile $archive
    if ((Get-FileHash -LiteralPath $archive -Algorithm SHA256).Hash -ne $ExpectedSha256) { throw 'Runner SHA256 mismatch.' }
    New-Item -ItemType Directory -Path $RunnerDirectory -Force | Out-Null
    Expand-Archive -LiteralPath $archive -DestinationPath $RunnerDirectory
    if (-not (Test-Path -LiteralPath (Join-Path $RunnerDirectory 'config.cmd'))) { throw 'Extraction failed.' }
    $secureToken = Read-Host 'GitHub registration token' -AsSecureString
    $token = [System.Net.NetworkCredential]::new('', $secureToken).Password
    if (-not $token) { throw 'Empty registration token.' }
    Push-Location $RunnerDirectory
    try {
        & .\config.cmd --url $c.githubUrl --token $token --name $RunnerName --runnergroup $c.runnerGroup --labels ($labels -join ',') --work _work --unattended --runasservice --windowslogonaccount $c.windows.account
        if ($LASTEXITCODE -ne 0) { throw 'Runner registration failed.' }
    } finally { Pop-Location }
    Assert-RunnerService $RunnerDirectory $RunnerName $c.windows.account $labels
    Write-Host 'Runner installed; local checks passed. Confirm labels and Idle on GitHub.'
} finally {
    Remove-Variable token,secureToken -ErrorAction SilentlyContinue
    Remove-Item -LiteralPath $tmp -Recurse -Force
}
