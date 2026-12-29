# Opens a project in an After Effects window of its own and waits until it is ready.
# Opening a project skips the Home screen, so nothing has to be clicked.
#   open-ae.ps1 project.aep [-Timeout 90]      Prints the process id, needed to close it later.
param([Parameter(Mandatory = $true)][string]$Project, [int]$Timeout = 90, [string]$AfterFx)
$ErrorActionPreference = 'Stop'
if (-not $AfterFx) {
    $AfterFx = Get-ChildItem "$env:ProgramFiles\Adobe" -Directory -Filter 'Adobe After Effects *' |
        Sort-Object Name -Descending | ForEach-Object { Join-Path $_.FullName 'Support Files' } |
        Where-Object { Test-Path (Join-Path $_ 'AfterFX.exe') } | Select-Object -First 1
}
$file = Get-Item -LiteralPath $Project
$process = Start-Process (Join-Path $AfterFx 'AfterFX.exe') -ArgumentList '-m', "`"$($file.FullName)`"" -PassThru
$end = (Get-Date).AddSeconds($Timeout)
while ((Get-Date) -lt $end) {
    Start-Sleep -Milliseconds 500
    $process.Refresh()
    if ($process.HasExited) { "CLOSED by itself with code $($process.ExitCode)"; exit 1 }
    if ($process.MainWindowTitle -like "*$($file.Name)*" -and $process.Responding) {
        Start-Sleep 3  # the viewer draws after the title appears
        "ready: pid $($process.Id)  '$($process.MainWindowTitle)'"
        exit 0
    }
}
"NOT READY after $Timeout s: pid $($process.Id)  '$($process.MainWindowTitle)'. Look at its window: a dialog may be waiting."
exit 1
