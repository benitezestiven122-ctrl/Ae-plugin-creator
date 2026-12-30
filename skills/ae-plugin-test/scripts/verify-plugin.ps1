# Tries a built plugin in After Effects without a window: puts it in place, runs the test scripts, takes it
# away again, and then judges their logs and frames.
#
#   verify-plugin.ps1 -Out <folder> [-Install a.aex,b.aex -Folder <plug-ins folder>] smoke.jsx looks.jsx
#
# Without -Install it tests what is already installed. Each name.jsx, made with assets/common.jsxinc, leaves in
# -Out a name.log that must end in "finished with 0 error(s)" and, if it compares frames, a name.pairs (see
# compare-frames.ps1). Ends with 1 unless everything is right.
[CmdletBinding(PositionalBinding = $false)]
param(
    [Parameter(Mandatory = $true)][string]$Out,
    [string[]]$Install = @(),
    [string]$Folder,
    [int]$Timeout = 170,
    [int]$Parallel = 3,
    [string]$AfterFx,
    [Parameter(Mandatory = $true, ValueFromRemainingArguments = $true)][string[]]$Script
)
$ErrorActionPreference = 'Stop'

New-Item -ItemType Directory -Force $Out | Out-Null
$Out = (Resolve-Path -LiteralPath $Out).ProviderPath
$scripts = @(foreach ($path in $Script) { (Resolve-Path -LiteralPath $path).ProviderPath })
$names = @($scripts | ForEach-Object { [IO.Path]::GetFileNameWithoutExtension($_) })
# With -File, PowerShell hands over a,b as one text.
$built = @($Install -split ',' | Where-Object { $_ } | ForEach-Object { (Resolve-Path -LiteralPath $_).ProviderPath })
if ($built -and -not (Test-Path -LiteralPath $Folder -PathType Container)) { throw '-Install needs -Folder: a folder where After Effects looks for plugins.' }

# Nothing of a run before may pass for one of this run.
foreach ($name in $names) { foreach ($type in 'log', 'pairs') { Remove-Item -LiteralPath "$Out\$name.$type" -ErrorAction SilentlyContinue } }

$pairs = @($built | ForEach-Object { [pscustomobject]@{ From = $_; To = Join-Path $Folder (Split-Path $_ -Leaf) } })
foreach ($pair in $pairs) {
    if (Test-Path -LiteralPath $pair.To) { throw "$($pair.To) is already there: another test is running, or it is installed to be used. Nothing was changed." }
}
$env:AE_TEST_OUT = $Out  # common.jsxinc writes there
$run = @{ Timeout = $Timeout; Parallel = $Parallel }
if ($AfterFx) { $run.AfterFx = $AfterFx }
$placed = @()
$bad = 0
try {
    foreach ($pair in $pairs) { $placed += $pair.To; Copy-Item -LiteralPath $pair.From $pair.To }
    & "$PSScriptRoot\run-ae.ps1" @run @scripts
    if ($LASTEXITCODE) { ++$bad }
} finally {
    # After Effects can hold the file for a moment after it ends.
    foreach ($file in $placed) {
        foreach ($try in 1..20) {
            Remove-Item -LiteralPath $file -Force -ErrorAction SilentlyContinue
            if (-not (Test-Path -LiteralPath $file)) { break }
            Start-Sleep -Milliseconds 300
        }
        if (Test-Path -LiteralPath $file) { ++$bad; "STILL INSTALLED: $file" }
    }
}

foreach ($name in $names) {
    "== $name"
    $log = @(Get-Content -LiteralPath "$Out\$name.log" -Encoding UTF8 -ErrorAction SilentlyContinue)
    if ($log) { $log } else { 'no log' }
    if (-not $log -or $log[-1] -ne 'finished with 0 error(s)') { ++$bad }
    if (Test-Path -LiteralPath "$Out\$name.pairs") {
        & "$PSScriptRoot\compare-frames.ps1" "$Out\$name.pairs"
        if ($LASTEXITCODE) { ++$bad }
    }
}
if ($bad) { 'FAILED' } else { 'all right' }
exit [int]($bad -gt 0)
