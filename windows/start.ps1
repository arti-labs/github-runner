#Requires -RunAsAdministrator

param(
    [string]$RunnerName = "arti-windows-01"
)

$ErrorActionPreference = "Stop"

Start-Service `
    -Name "actions.runner.arti-labs.$RunnerName"
