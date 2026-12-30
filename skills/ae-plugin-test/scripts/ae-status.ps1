# Tells which After Effects are open and whether each one has the plugin that is on disk.
# Changes nothing.   ae-status.ps1 [-Plugin MyPlugin.aex]
param([string]$Plugin)

# The linker's stamp and the image size tell two builds apart; file dates do not, because copying a
# file changes them. The open After Effects keeps the stamp of the build it loaded in its memory.
Add-Type @'
using System; using System.Runtime.InteropServices;
public static class OtherProcess {
    [DllImport("kernel32.dll")] public static extern IntPtr OpenProcess(int access, bool inherit, int id);
    [DllImport("kernel32.dll")] public static extern bool ReadProcessMemory(IntPtr process, IntPtr from, byte[] into, IntPtr size, out IntPtr read);
    [DllImport("kernel32.dll")] public static extern bool CloseHandle(IntPtr handle);
}
'@
function Get-Build([byte[]]$Header) {
    $pe = [BitConverter]::ToInt32($Header, 0x3c)
    '{0:X8}-{1}' -f [BitConverter]::ToUInt32($Header, $pe + 8), [BitConverter]::ToUInt32($Header, $pe + 80)
}
function Get-FileBuild([string]$Path) {
    $header = New-Object byte[] 4096
    $file = [IO.File]::Open($Path, 'Open', 'Read', 'ReadWrite,Delete')
    try { [void]$file.Read($header, 0, 4096) } finally { $file.Close() }
    Get-Build $header
}
function Get-LoadedBuild($Process, $Module) {
    $header = New-Object byte[] 4096; $read = [IntPtr]::Zero
    $handle = [OtherProcess]::OpenProcess(0x0410, $false, $Process.Id)
    if ($handle -eq [IntPtr]::Zero) { return $null }
    $ok = [OtherProcess]::ReadProcessMemory($handle, $Module.BaseAddress, $header, [IntPtr]4096, [ref]$read)
    [void][OtherProcess]::CloseHandle($handle)
    if ($ok) { Get-Build $header }
}

$ae = Get-ChildItem "$env:ProgramFiles\Adobe" -Directory -Filter 'Adobe After Effects *' -ErrorAction SilentlyContinue
$places = @($ae | ForEach-Object { Join-Path $_.FullName 'Support Files\Plug-ins' }) +
    "$env:ProgramFiles\Adobe\Common\Plug-ins\7.0\MediaCore"

$copies = @()
if ($Plugin) {
    # The plugin may sit behind a folder link, which -Recurse does not follow in PowerShell 5.
    foreach ($place in $places | Where-Object { Test-Path $_ }) {
        $folders = @(Get-Item $place) + @(Get-ChildItem $place -Directory -Recurse -ErrorAction SilentlyContinue)
        $copies += foreach ($folder in $folders) {
            Get-Item (Join-Path $folder.FullName $Plugin) -ErrorAction SilentlyContinue
        }
    }
    foreach ($copy in $copies) { "installed  $($copy.LastWriteTime.ToString('yyyy-MM-dd HH:mm:ss'))  $($copy.Length) bytes  build $(Get-FileBuild $copy.FullName)  $($copy.FullName)" }
    if ($copies.Count -eq 0) { "installed  NOWHERE: no $Plugin under Plug-ins or MediaCore" }
    if ($copies.Count -gt 1) { "WARNING    several copies: After Effects loads only one, maybe the old one" }
}

# One that has ended can stay in the list for a while.
$open = @(Get-Process AfterFX -ErrorAction SilentlyContinue | Where-Object { -not $_.HasExited })
if ($open.Count -eq 0) { 'open       no After Effects' }
foreach ($process in $open) {
    "open       pid $($process.Id)  since $($process.StartTime.ToString('yyyy-MM-dd HH:mm:ss'))  responding=$($process.Responding)  '$($process.MainWindowTitle)'"
    if (-not $Plugin) { continue }
    $module = $process.Modules | Where-Object { $_.ModuleName -eq $Plugin } | Select-Object -First 1
    $newest = $copies | Sort-Object LastWriteTime -Descending | Select-Object -First 1
    $before = $newest -and $process.StartTime -lt $newest.LastWriteTime
    if ($module) {
        $loaded = Get-LoadedBuild $process $module
        if (-not $loaded) {
            "           UNKNOWN: could not read the build it loaded; it started $(if ($before) { 'before' } else { 'after' }) the file was written"
        } elseif ($copies | Where-Object { (Get-FileBuild $_.FullName) -eq $loaded }) {
            "           current: the build it loaded is the one on disk ($loaded)"
        } else {
            "           STALE: it has another build in memory ($loaded), not the one on disk. Restart it."
        }
    } elseif ($before) {
        '           not loaded yet, but it started before this build: its panel can be the older one. Restart it.'
    } else {
        '           not loaded yet: normal until a project uses the effect'
    }
}
