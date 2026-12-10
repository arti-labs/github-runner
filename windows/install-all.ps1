#Requires -RunAsAdministrator
param([ValidateRange(1,99)][int]$Count = 3, [string]$RunnerVersion = "2.338.2", [string]$ExpectedSha256)
$ErrorActionPreference = "Stop"
for ($i = 1; $i -le $Count; $i++) {
    $name = "arti-windows-{0:D2}" -f $i
    & "$PSScriptRoot\install.ps1" -RunnerName $name -RunnerVersion $RunnerVersion -ExpectedSha256 $ExpectedSha256
}
