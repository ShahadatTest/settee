$ErrorActionPreference='Stop'
$root=Split-Path -Parent $PSScriptRoot
& (Join-Path $root 'scripts\Build-Native.ps1')
Add-Type @'
using System;
using System.Runtime.InteropServices;
public static class WorkspaceHostTest {
 [StructLayout(LayoutKind.Sequential)] public struct RECT {public int Left,Top,Right,Bottom;}
 [DllImport("user32.dll")] public static extern bool GetWindowRect(IntPtr h,out RECT r);
 [DllImport("user32.dll")] public static extern bool PostMessage(IntPtr h,uint m,IntPtr w,IntPtr l);
 [DllImport("user32.dll")] public static extern IntPtr SetThreadDpiAwarenessContext(IntPtr p);
}
'@
$temp=Join-Path ([IO.Path]::GetTempPath()) ('settee-host-'+[guid]::NewGuid().ToString('N'))
New-Item -ItemType Directory -Path $temp | Out-Null
$hostProcess=$null
try {
 $old=[WorkspaceHostTest]::SetThreadDpiAwarenessContext([IntPtr](-4))
 $manifest=Join-Path $temp 'layout.json'
 @{name='CI workspace';profileId='test';script='unused';session=$temp;log=(Join-Path $temp 'log');moverControl=(Join-Path $temp 'control');width=800;height=600;panes=@(@{index=0;x=0;y=0;width=400;height=600;name='Test source';process='Settee.UnusedTest';role='video'},@{index=1;x=400;y=0;width=400;height=600;name='';process='';role=''})} | ConvertTo-Json -Depth 6 | Set-Content -LiteralPath $manifest -Encoding UTF8
 $hostProcess=Start-Process (Join-Path $root 'build\native\Settee.WorkspaceHost.exe') -ArgumentList ('"'+$manifest+'"') -PassThru
 $ready=Join-Path $temp 'ready';$until=(Get-Date).AddSeconds(15)
 while(-not(Test-Path $ready) -and (Get-Date) -lt $until){if($hostProcess.HasExited){break};Start-Sleep -Milliseconds 100}
 if(-not(Test-Path $ready)){throw 'Workspace host did not create its window.'}
 $hwnd=[IntPtr]([long](Get-Content $ready -Raw))
 $rect=New-Object 'WorkspaceHostTest+RECT'
 if(-not [WorkspaceHostTest]::GetWindowRect($hwnd,[ref]$rect) -or ($rect.Right-$rect.Left) -ne 800 -or ($rect.Bottom-$rect.Top) -ne 600){throw 'Workspace host dimensions incorrect.'}
 [void][WorkspaceHostTest]::PostMessage($hwnd,0x10,[IntPtr]::Zero,[IntPtr]::Zero)
 if(-not $hostProcess.WaitForExit(5000)){throw 'Workspace host did not close.'}
 if((Get-Content (Join-Path $temp 'stop') -Raw).Trim() -ne 'stop'){throw 'Workspace cancellation signal missing.'}
 Write-Host 'Native workspace host opened with correct dimensions and cancelled its session on close.'
} finally {
 if($hostProcess -and -not $hostProcess.HasExited){$hostProcess.Kill()}
 if($old -ne [IntPtr]::Zero){[void][WorkspaceHostTest]::SetThreadDpiAwarenessContext($old)}
 Remove-Item -LiteralPath $temp -Recurse -Force -ErrorAction SilentlyContinue
}
