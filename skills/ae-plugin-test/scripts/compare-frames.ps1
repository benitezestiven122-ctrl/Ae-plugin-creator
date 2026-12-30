# Compares pairs of frames and says how far apart they are.
#
#   compare-frames.ps1 <list> [<list> ...]
#
# Each line of a list is:  a.png b.png mean peak
# The names are relative to the list and have no spaces. The limits are in steps of 255: the mean of all the
# channels and the largest difference. "different" as the mean asks for the opposite: that they are not equal.
# Pixels that are transparent in both are left out. Ends with 1 unless every pair is right.
[CmdletBinding(PositionalBinding = $false)]
param([Parameter(Mandatory = $true, ValueFromRemainingArguments = $true)][string[]]$List)
$ErrorActionPreference = 'Stop'

Add-Type -ReferencedAssemblies System.Drawing @'
using System; using System.Drawing; using System.Drawing.Imaging; using System.IO; using System.Runtime.InteropServices;
public static class AeFrames {
    static byte[] Read(string path, out int width, out int height) {
        using (var file = File.OpenRead(path)) using (var image = new Bitmap(file)) {
            width = image.Width; height = image.Height;
            var data = image.LockBits(new Rectangle(0, 0, width, height), ImageLockMode.ReadOnly, PixelFormat.Format32bppArgb);
            var bytes = new byte[width * 4 * height];
            for (int y = 0; y < height; ++y) Marshal.Copy(IntPtr.Add(data.Scan0, y * data.Stride), bytes, y * width * 4, width * 4);
            image.UnlockBits(data);
            return bytes;
        }
    }
    // The mean and the largest difference, or null if the sizes are not the same.
    public static double[] Apart(string a, string b) {
        int w, h, w2, h2;
        byte[] one = Read(a, out w, out h), two = Read(b, out w2, out h2);
        if (w != w2 || h != h2) return null;
        long sum = 0; int most = 0;
        for (int i = 0; i < one.Length; i += 4) {
            if (one[i + 3] == 0 && two[i + 3] == 0) continue;
            for (int c = 0; c < 4; ++c) { int d = Math.Abs(one[i + c] - two[i + c]); sum += d; if (d > most) most = d; }
        }
        return new double[] { (double)sum / one.Length, most };
    }
}
'@

$number = [Globalization.CultureInfo]::InvariantCulture
$bad = 0
foreach ($path in $List) {
    $full = (Resolve-Path -LiteralPath $path).ProviderPath
    $folder = Split-Path $full
    foreach ($line in Get-Content -LiteralPath $full -Encoding UTF8) {
        if (-not $line.Trim()) { continue }
        $a, $b, $mean, $peak = -split $line
        $ok = $false
        try {
            if ($null -eq $peak) { throw 'the line needs four values' }
            $apart = [AeFrames]::Apart((Join-Path $folder $a), (Join-Path $folder $b))
            if ($null -eq $apart) { throw 'of different sizes' }
            $ok = if ($mean -eq 'different') { $apart[1] -gt 0 }
                else { $apart[0] -le [double]::Parse($mean, $number) + 1e-6 -and $apart[1] -le [double]::Parse($peak, $number) }
            $text = [string]::Format($number, 'mean {0:F3}, most {1}', $apart[0], $apart[1])
        } catch { $text = $_.Exception.GetBaseException().Message }
        if (-not $ok) { ++$bad }
        '{0,-7}{1} {2}: {3}' -f $(if ($ok) { 'ok' } else { 'FAILED' }), $a, $b, $text
    }
}
exit [int]($bad -gt 0)
