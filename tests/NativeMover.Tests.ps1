$ErrorActionPreference='Stop'
$root=Split-Path -Parent $PSScriptRoot
$build=Join-Path $root 'build\native'
& (Join-Path $root 'scripts\Build-Native.ps1')
$csc=Join-Path $env:WINDIR 'Microsoft.NET\Framework64\v4.0.30319\csc.exe'
if (-not (Test-Path $csc)) { $csc=Join-Path $env:WINDIR 'Microsoft.NET\Framework\v4.0.30319\csc.exe' }
& $csc /nologo /target:winexe /reference:System.Windows.Forms.dll "/out:$build\Settee.WindowTestHost.exe" (Join-Path $root 'native\WindowTestHost.cs')
if ($LASTEXITCODE -ne 0) { throw 'Synthetic host build failed.' }
Add-Type @'
using System;
using System.Runtime.InteropServices;
public static class NativeMoverTest {
 [StructLayout(LayoutKind.Sequential)] public struct RECT {public int Left,Top,Right,Bottom;}
 [DllImport("user32.dll")] public static extern IntPtr SetThreadDpiAwarenessContext(IntPtr p);
 [DllImport("user32.dll")] public static extern bool GetWindowRect(IntPtr h,out RECT r);
 [DllImport("user32.dll")] public static extern bool SetWindowPos(IntPtr h,IntPtr a,int x,int y,int w,int ht,uint flags);
}
'@
$temp=Join-Path ([IO.Path]::GetTempPath()) ('settee-native-'+[guid]::NewGuid().ToString('N'))
New-Item -ItemType Directory -Path $temp | Out-Null
$client=$null;$worker=$null
function Wait-File($path) {
    $until=(Get-Date).AddSeconds(20)
    do {
        if (Test-Path -LiteralPath $path) {try{$v=(Get-Content -LiteralPath $path -Raw).Trim();if($v){return $v}}catch{}}
        Start-Sleep -Milliseconds 100
    } until ((Get-Date) -gt $until)
    throw "File missing: $path"
}
function Wait-Rect($hwnd,$x,$y,$w,$h) {
    $until=(Get-Date).AddSeconds(10)
    do {
        $r=New-Object 'NativeMoverTest+RECT'
        if ([NativeMoverTest]::GetWindowRect($hwnd,[ref]$r) -and $r.Left -eq $x -and $r.Top -eq $y -and ($r.Right-$r.Left) -eq $w -and ($r.Bottom-$r.Top) -eq $h) { return }
        Start-Sleep -Milliseconds 100
    } until ((Get-Date) -gt $until)
    throw "Native mover rectangle mismatch: $($r.Left),$($r.Top) to $($r.Right),$($r.Bottom)"
}
try {
    $previousDpi=[NativeMoverTest]::SetThreadDpiAwarenessContext([IntPtr](-4))
    $handleFile=Join-Path $temp 'handle';$log=Join-Path $temp 'log'
    $client=Start-Process (Join-Path $build 'Settee.WindowTestHost.exe') -ArgumentList ('"'+$handleFile+'"') -PassThru
    $hwnd=[IntPtr]([long](Wait-File $handleFile))
    $control=Join-Path $temp 'control'
    # Wide, shallow and narrow, tall layouts, followed by simulated game resize.
    foreach ($rect in @(@{x=40;y=70;w=850;h=320},@{x=440;y=40;w=460;h=620})) {
        $generation=[guid]::NewGuid().ToString('N');$status=Join-Path $temp $generation
        Set-Content -LiteralPath $control -Value $generation -Encoding ascii
        $worker=Start-Process (Join-Path $build 'Settee.WindowMover.exe') -ArgumentList @('--process','Settee.WindowTestHost','--x',$rect.x,'--y',$rect.y,'--width',$rect.w,'--height',$rect.h,'--timeout','15','--auto','True','--log',('"'+$log+'"'),'--status',('"'+$status+'"'),'--control',('"'+$control+'"'),'--generation',$generation,'--hwnd',$hwnd.ToInt64()) -PassThru
        $res=Wait-File $status
        if ($res -ne 'positioned') { throw "Native mover returned: $res" }
        Wait-Rect $hwnd $rect.x $rect.y $rect.w $rect.h
        [void][NativeMoverTest]::SetWindowPos($hwnd,[IntPtr]::Zero,10,10,640,480,0x14)
        Wait-Rect $hwnd $rect.x $rect.y $rect.w $rect.h
        Set-Content -LiteralPath $control -Value 'stop' -Encoding ascii
        if (-not $worker.WaitForExit(5000)) { throw 'Native mover did not stop after supersession.' }
    }
    Write-Host 'Native mover performed and maintained both actual Win32 window layouts.'
} catch {
    if ($log -and (Test-Path $log)) { Get-Content $log | Write-Host }
    throw
} finally {
    if ($worker -and -not $worker.HasExited) { $worker.Kill() }
    if ($client -and -not $client.HasExited) { $client.Kill() }
    if ($previousDpi -ne [IntPtr]::Zero) { [void][NativeMoverTest]::SetThreadDpiAwarenessContext($previousDpi) }
    Remove-Item -LiteralPath $temp -Recurse -Force -ErrorAction SilentlyContinue
}
