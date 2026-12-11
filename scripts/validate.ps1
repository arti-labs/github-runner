param()
$ErrorActionPreference = 'Stop'
$root = Split-Path $PSScriptRoot -Parent
Push-Location $root
try {
    Get-ChildItem windows,scripts,tests -Filter *.ps1 -Recurse | ForEach-Object {
        $tokens = $null; $errors = $null
        [void][System.Management.Automation.Language.Parser]::ParseFile($_.FullName, [ref]$tokens, [ref]$errors)
        if ($errors) { throw ($errors | Out-String) }
    }
    . "$PSScriptRoot/common.ps1"
    Get-RunnerConfig | Out-Null
    & "$root/tests/config.ps1"
    & "$root/tests/status.ps1"
    $python = if ($env:OS -eq 'Windows_NT') { (Get-Command python).Source } else { (Get-Command python3).Source }
    & $python "$root/tests/config_test.py"
    if ($LASTEXITCODE -ne 0) { throw 'Inventory tests failed.' }
    $bash = if ($env:OS -eq 'Windows_NT') { 'C:\Program Files\Git\bin\bash.exe' } else { 'bash' }
    Get-ChildItem linux -Filter *.sh | ForEach-Object {
        & $bash -n $_.FullName
        if ($LASTEXITCODE -ne 0) { throw "Bash syntax failed: $($_.Name)" }
    }
    & $bash "$root/tests/linux-common.sh" $python
    if ($LASTEXITCODE -ne 0) { throw 'Linux guard tests failed.' }
    & $bash -n entrypoint.sh
    if ($LASTEXITCODE -ne 0) { throw 'Entrypoint syntax failed.' }
    $previousEnvFile = $env:RUNNER_ENV_FILE
    try {
        $env:RUNNER_ENV_FILE = '.env.example'
        & docker compose --env-file .env.example --profile legacy config --quiet
        if ($LASTEXITCODE -ne 0) { throw 'Compose configuration failed.' }
    } finally { $env:RUNNER_ENV_FILE = $previousEnvFile }
    Write-Host 'Validation passed: PowerShell, inventory guards, Bash, Compose. No services changed.'
} finally { Pop-Location }
