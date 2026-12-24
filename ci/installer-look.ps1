# Installs by clicking, like a person, and takes a picture of every page.
param($setup,$out)
Add-Type -AssemblyName System.Drawing,System.Windows.Forms
Add-Type @'
using System;using System.Runtime.InteropServices;
public class W{[DllImport("user32.dll")]public static extern bool ClientToScreen(IntPtr h,ref P p);[DllImport("user32.dll")]public static extern bool SetCursorPos(int x,int y);[DllImport("user32.dll")]public static extern void mouse_event(int f,int x,int y,int d,int e);[DllImport("user32.dll")]public static extern bool SetForegroundWindow(IntPtr h);public struct P{public int X,Y;}}
'@
function Shot($n){$b=[System.Windows.Forms.Screen]::PrimaryScreen.Bounds;$m=New-Object Drawing.Bitmap $b.Width,$b.Height;$g=[Drawing.Graphics]::FromImage($m);$g.CopyFromScreen(0,0,0,0,$m.Size);$m.Save("$out\$n.png")}
function Click($h,$x,$y){$p=New-Object W+P;$p.X=$x;$p.Y=$y;[W]::ClientToScreen($h,[ref]$p)|Out-Null;[W]::SetForegroundWindow($h)|Out-Null;[W]::SetCursorPos($p.X,$p.Y)|Out-Null;Start-Sleep -m 200;[W]::mouse_event(2,0,0,0,0);[W]::mouse_event(4,0,0,0,0)}
New-Item -ItemType Directory -Force $out | Out-Null
$p=Start-Process $setup -PassThru;for($i=0;$i -lt 60 -and $p.MainWindowHandle -eq 0;$i++){Start-Sleep -m 500;$p.Refresh()}
Start-Sleep 2;Shot 'i1_install';$h=$p.MainWindowHandle;Click $h 652 396;Start-Sleep -m 2500;Shot 'i2_progress';Start-Sleep -m 700;Shot 'i2b_progress';Start-Sleep 2;Shot 'i3_progress'
for($i=0;$i -lt 60;$i++){Start-Sleep 1;if(Test-Path "$env:LOCALAPPDATA\Programs\ProCut\Uninstall ProCut.exe"){break}}
Start-Sleep 4;Shot 'i4_ready';Click $h 652 396;Start-Sleep 9;Shot 'i5_app'
"installer closed: $($p.HasExited)   app open: $([bool](Get-Process ProCut -ErrorAction SilentlyContinue))" | Tee-Object "$out\look.txt"
# once more while ProCut is open, as when a new version is put over the old one
$p=Start-Process $setup -PassThru;for($i=0;$i -lt 60 -and $p.MainWindowHandle -eq 0;$i++){Start-Sleep -m 500;$p.Refresh()}
Start-Sleep 2;$h=$p.MainWindowHandle;Click $h 652 396;Start-Sleep 5;Shot 'j1_over_open';Start-Sleep 6;Shot 'j2_over_open';Start-Sleep 14;Shot 'j3_over_open';Click $h 652 396;Start-Sleep 8;Shot 'j4_app'
"second time closed: $($p.HasExited)   app open: $([bool](Get-Process ProCut -ErrorAction SilentlyContinue))" | Tee-Object -Append "$out\look.txt"
Get-Process ProCut -ErrorAction SilentlyContinue | Stop-Process -Force
Start-Process -Wait "$env:LOCALAPPDATA\Programs\ProCut\Uninstall ProCut.exe" -ArgumentList '/S';Start-Sleep 6
# an older ProCut in Program Files, for all users, that is open: the new one goes over it
Start-Process -Wait $setup -ArgumentList '/S','/allusers';$f="$env:ProgramFiles\ProCut\ProCut.exe";"in Program Files: $(Test-Path $f)" | Tee-Object -Append "$out\look.txt"
$old=(Get-Item $f).LastWriteTime;Set-Content "$env:ProgramFiles\ProCut\resources\old.txt" 'old';Start-Process $f;Start-Sleep 8
$p=Start-Process $setup -PassThru;for($i=0;$i -lt 60 -and $p.MainWindowHandle -eq 0;$i++){Start-Sleep -m 500;$p.Refresh()}
Start-Sleep 2;Shot 'k1_all_users';$h=$p.MainWindowHandle;Click $h 652 396;Start-Sleep 26;Shot 'k2_all_users';Click $h 652 396;Start-Sleep 8;Shot 'k3_app'
"over Program Files: closed $($p.HasExited)   old file gone: $(!(Test-Path "$env:ProgramFiles\ProCut\resources\old.txt"))   there: $(Test-Path $f)   also in user folder: $(Test-Path "$env:LOCALAPPDATA\Programs\ProCut\ProCut.exe")   open: $((Get-Process ProCut -ErrorAction SilentlyContinue | Select-Object -First 1).Path)" | Tee-Object -Append "$out\look.txt"
Get-Process ProCut -ErrorAction SilentlyContinue | Stop-Process -Force;Start-Process "$env:ProgramFiles\ProCut\Uninstall ProCut.exe";Start-Sleep 4;Shot 'i6_uninstall'
Get-Process | Where-Object {$_.ProcessName -match '^Un'} | Stop-Process -Force
