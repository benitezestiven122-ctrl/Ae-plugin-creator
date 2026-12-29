# Runs ExtendScript files in After Effects without a window: no mouse, no focus, and any After
# Effects the user has open is left alone. Each script gets a process of its own, a few at once.
#
#   run-ae.ps1 [-Timeout 110] [-Parallel 3] [-AfterFx <folder>] a.jsx b.jsx ...
#
# Prints one line per script: ok, ERROR (it threw), CRASH (After Effects ended before the script did)
# or HANG (stopped at the timeout). "ok" means the script reached its end; read its own log for
# its results. Ends with 1 unless all are ok.
[CmdletBinding(PositionalBinding = $false)]
param(
    [int]$Timeout = 110,
    [int]$Parallel = 3,
    [string]$AfterFx,
    [Parameter(Mandatory = $true, ValueFromRemainingArguments = $true)][string[]]$Script
)
$ErrorActionPreference = 'Stop'

if (-not $AfterFx) {
    $AfterFx = Get-ChildItem "$env:ProgramFiles\Adobe" -Directory -Filter 'Adobe After Effects *' |
        Sort-Object Name -Descending | ForEach-Object { Join-Path $_.FullName 'Support Files' } |
        Where-Object { Test-Path (Join-Path $_ 'AfterFX.com') } | Select-Object -First 1
}
if (-not $AfterFx -or -not (Test-Path (Join-Path $AfterFx 'AfterFX.com'))) {
    throw 'AfterFX.com was not found: pass the Support Files folder with -AfterFx.'
}
$files = foreach ($path in $Script) { (Resolve-Path -LiteralPath $path).ProviderPath }

$work = Join-Path ([IO.Path]::GetTempPath()) ('run-ae-' + [guid]::NewGuid().ToString('N').Substring(0, 8))
New-Item -ItemType Directory $work | Out-Null

# After Effects still has hidden windows, and one of them can hold the keyboard. A key pressed by the
# person then ends After Effects ("exit code 1") and is lost to them. On a desktop of its own no key
# reaches it.
Add-Type @'
using System; using System.ComponentModel; using System.IO; using System.Runtime.InteropServices;
public static class AeDesktop {
    [StructLayout(LayoutKind.Sequential, CharSet = CharSet.Unicode)] struct Startup {
        public int size; public string reserved, desktop, title; public int x, y, width, height, columns,
        rows, fill, flags; public short show, reservedSize; public IntPtr reservedData, input, output, error; }
    [StructLayout(LayoutKind.Sequential)] struct Created { public IntPtr process, thread; public int id, threadId; }
    [DllImport("user32.dll", CharSet = CharSet.Unicode, SetLastError = true)] static extern IntPtr CreateDesktopW(
        string name, IntPtr device, IntPtr mode, int flags, uint access, IntPtr security);
    [DllImport("kernel32.dll", CharSet = CharSet.Unicode, SetLastError = true)] static extern bool CreateProcessW(
        string file, string line, IntPtr process, IntPtr thread, bool inherit, uint flags, IntPtr environment,
        string folder, ref Startup startup, out Created created);
    [DllImport("kernel32.dll")] static extern bool CloseHandle(IntPtr handle);
    const string Name = "ae-windowless";
    static IntPtr desktop;  // stays open while this script runs
    static FileStream Output(string path) {
        return new FileStream(path, FileMode.Create, FileAccess.Write, FileShare.ReadWrite | FileShare.Inheritable);
    }
    public static int Start(string exe, string line, string output, string error) {
        if (desktop == IntPtr.Zero) desktop = CreateDesktopW(Name, IntPtr.Zero, IntPtr.Zero, 0, 0x10000000, IntPtr.Zero);
        if (desktop == IntPtr.Zero) throw new Win32Exception();
        using (var o = Output(output)) using (var e = Output(error)) {
            var startup = new Startup { desktop = Name, flags = 0x101, show = 0,  // hidden, with these outputs
                output = o.SafeFileHandle.DangerousGetHandle(), error = e.SafeFileHandle.DangerousGetHandle() };
            startup.size = Marshal.SizeOf(startup);
            Created created;
            if (!CreateProcessW(exe, line, IntPtr.Zero, IntPtr.Zero, true, 0x10, IntPtr.Zero, null, ref startup, out created))
                throw new Win32Exception();  // 0x10: a console of its own
            CloseHandle(created.process); CloseHandle(created.thread);
            return created.id;
        }
    }
}
'@

function Start-Script(
[string]$file, [int]$number) {
    $state = Join-Path $work "$number.state"
    $wrapper = Join-Path $work "$number.jsx"
    # An alert would wait for ever for a click that nobody can make, so it is written down instead.
    $code = @'
(function () {
    function note(text) {
        var file = new File(STATE);
        file.encoding = "UTF-8";
        if (file.open("a")) { file.writeln(String(text).replace(/[\r\n]+/g, " | ")); file.close(); }
    }
    $.global.alert = function (text) { note("alert: " + text); };
    $.global.confirm = function (text) { note("confirm, answered no: " + text); return false; };
    $.global.prompt = function (text) { note("prompt, cancelled: " + text); return null; };
    note("start");
    try { $.evalFile(new File(TARGET)); note("END"); }
    catch (e) { note("ERROR " + e.toString() + " (" + (e.fileName || "") + " line " + e.line + ")"); }
})();
'@
    $quote = { param($text) '"' + $text.Replace('\', '/').Replace('"', '\"') + '"' }
    $code = $code.Replace('STATE', (& $quote $state)).Replace('TARGET', (& $quote $file))
    [IO.File]::WriteAllText($wrapper, $code, (New-Object Text.UTF8Encoding $true))
    $exe = Join-Path $AfterFx 'AfterFX.com'
    $process = [Diagnostics.Process]::GetProcessById([AeDesktop]::Start($exe,
        "`"$exe`" -noui -m -r `"$wrapper`"", "$work\$number.out", "$work\$number.err"))
    $null = $process.Handle  # without it the exit code is lost
    [pscustomobject]@{ File = $file; Process = $process; State = $state; Start = Get-Date }
}

# Stops only what this script started: AfterFX.com and the AfterFX.exe under it.
function Stop-Tree([int]$id) {
    Get-CimInstance Win32_Process -Filter "ParentProcessId=$id" | ForEach-Object { Stop-Tree $_.ProcessId }
    Stop-Process -Id $id -Force -ErrorAction SilentlyContinue
}

$env:AE_WINDOWLESS = '1'  # a script asks for it with $.getenv("AE_WINDOWLESS")
$waiting = New-Object Collections.Queue (, @($files))
$running = @()
$bad = 0
$number = 0
try {
    while ($waiting.Count -or $running) {
        while ($running.Count -lt $Parallel -and $waiting.Count) {
            $running += Start-Script $waiting.Dequeue() (++$number)
        }
        foreach ($run in @($running)) {
            $seconds = ((Get-Date) - $run.Start).TotalSeconds
            $ended = $run.Process.HasExited
            if (-not $ended -and $seconds -lt $Timeout) { continue }
            if (-not $ended) { Stop-Tree $run.Process.Id }
            $notes = @(Get-Content -LiteralPath $run.State -Encoding UTF8 -ErrorAction SilentlyContinue)
            $result = if ($notes -match '^ERROR ') { 'ERROR' }
                elseif ($notes -contains 'END') { 'ok' }
                elseif ($ended) { 'CRASH' } else { 'HANG' }
            if ($result -ne 'ok') { ++$bad }
            '{0,-6}{1,4:N0} s  {2}' -f $result, $seconds, $run.File
            $notes | Where-Object { $_ -notin 'start', 'END' } | ForEach-Object { "         $_" }
            if ($result -eq 'CRASH') { "         exit code $($run.Process.ExitCode)" }
            if ($notes.Count -eq 0) { '         the script never started' }
            $running = @($running | Where-Object { $_ -ne $run })
        }
        Start-Sleep -Milliseconds 250
    }
} finally {
    foreach ($run in $running) { Stop-Tree $run.Process.Id }
}
if ($bad) {
    "What After Effects printed is in $work"
} else {
    # After Effects may hold its output files for a moment after it ends; a leftover does no harm.
    for ($try = 0; $try -lt 10 -and (Test-Path -LiteralPath $work); ++$try) {
        if ($try) { Start-Sleep -Milliseconds 300 }
        Remove-Item -LiteralPath $work -Recurse -Force -ErrorAction SilentlyContinue
    }
}
exit [int]($bad -gt 0)
