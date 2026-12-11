param(
    [Parameter(Mandatory)][ValidateSet('config','build','start','stop','status')][string]$Action,
    [string]$ExpectedEngineId,
    [ValidateSet('runner-01','runner-02','runner-03')][string]$Service = 'runner-01'
)
$ErrorActionPreference = 'Stop'
Push-Location (Join-Path $PSScriptRoot '..')
try {
    if ($Action -ne 'config') {
        if (-not $ExpectedEngineId) { throw 'Supply the approved CI Docker Engine ID. Production Engine is prohibited.' }
        $actual = & docker info --format '{{.ID}}'
        if ($LASTEXITCODE -ne 0 -or $actual.Trim() -ne $ExpectedEngineId) { throw 'Docker Engine identity mismatch.' }
    }
    switch ($Action) {
        config { & docker compose --profile legacy config --quiet }
        build {
            if ($Service -ne 'runner-01') { throw 'Only runner-01 defines the shared image build.' }
            & docker compose --profile legacy build runner-01
        }
        start { & docker compose --profile legacy up -d --no-build $Service }
        stop { & docker compose --profile legacy stop $Service }
        status { & docker compose --profile legacy ps $Service }
    }
    if ($LASTEXITCODE -ne 0) { throw 'Docker Compose failed.' }
} finally { Pop-Location }
