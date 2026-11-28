# This file is released under "GNU General Public License 3.0".
# Please see the LICENSE file that should have been included as part of this package.
#
# Saves a running game window every few seconds as PNG frames, for looking at a windowed run
# afterwards. Captures only that window's own content (PrintWindow), not the rest of the screen.
#   powershell -File tools/anomech_capture_window.ps1 -OutDir <folder> [-Seconds 120] [-Every 4]
#       [-ProcessPattern "Godot_v4.7*"]
param([string]$ProcessPattern = "Godot_v4.7*", [Parameter(Mandatory)][string]$OutDir, [int]$Seconds = 120, [int]$Every = 4)
Add-Type -AssemblyName System.Drawing
Add-Type @"
using System;
using System.Runtime.InteropServices;
public static class AnoMechCaptureWin {
  [StructLayout(LayoutKind.Sequential)] public struct RECT { public int Left, Top, Right, Bottom; }
  [DllImport("user32.dll")] public static extern bool GetWindowRect(IntPtr h, out RECT r);
  [DllImport("user32.dll")] public static extern bool PrintWindow(IntPtr h, IntPtr dc, uint flags);
}
"@
New-Item -ItemType Directory -Force $OutDir | Out-Null
$end = (Get-Date).AddSeconds($Seconds)
$n = 0
while ((Get-Date) -lt $end) {
  $p = Get-Process | Where-Object { $_.ProcessName -like $ProcessPattern -and $_.MainWindowHandle -ne 0 } | Select-Object -First 1
  if ($p) {
    $r = New-Object AnoMechCaptureWin+RECT
    [void][AnoMechCaptureWin]::GetWindowRect($p.MainWindowHandle, [ref]$r)
    $w = $r.Right - $r.Left; $h = $r.Bottom - $r.Top
    if ($w -gt 50 -and $h -gt 50) {
      $bmp = New-Object System.Drawing.Bitmap $w, $h
      $g = [System.Drawing.Graphics]::FromImage($bmp)
      $dc = $g.GetHdc()
      # 2 = PW_RENDERFULLCONTENT, which also captures GPU-drawn content.
      [void][AnoMechCaptureWin]::PrintWindow($p.MainWindowHandle, $dc, 2)
      $g.ReleaseHdc($dc); $g.Dispose()
      $bmp.Save((Join-Path $OutDir ("frame_{0:D3}.png" -f $n)), [System.Drawing.Imaging.ImageFormat]::Png)
      $bmp.Dispose()
      $n++
    }
  }
  Start-Sleep -Seconds $Every
}
"captured $n frames"
