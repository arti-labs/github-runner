param(
    [string]$RunnerName = "arti-windows-01"
)

Get-Service `
    -Name "actions.runner.arti-labs.$RunnerName" |
    Format-Table Name, Status, StartType -AutoSize
