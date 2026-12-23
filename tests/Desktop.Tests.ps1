$ErrorActionPreference='Stop'
$root=Split-Path -Parent $PSScriptRoot
$build=Join-Path $root 'build\native'
# A global low-level hook on the desktop UI thread can stall unrelated applications.
# Prevent its accidental reintroduction in the desktop input path.
if ((Get-Content (Join-Path $root 'native\DesktopApp.cs') -Raw) -match 'SetWindowsHookEx|WH_KEYBOARD_LL') {
    throw 'Global keyboard hooks must not be used in the desktop input path.'
}
$csc=Join-Path $env:WINDIR 'Microsoft.NET\Framework64\v4.0.30319\csc.exe'
& $csc /nologo /target:exe /reference:System.Windows.Forms.dll /reference:System.Drawing.dll "/out:$build\Settee.DockTest.exe" (Join-Path $root 'native\NativeDock.cs') (Join-Path $root 'native\DockTest.cs')
if ($LASTEXITCODE -ne 0) { throw 'Dock test compilation failed.' }
& (Join-Path $build 'Settee.DockTest.exe') (Join-Path $build 'Settee.WindowTestHost.exe')
if ($LASTEXITCODE -ne 0) { throw 'Dock test failed.' }
# Exercise the actual packaged WebView2 desktop window, not a regular browser.
foreach ($mode in 'embedded','compatibility') {
$temp=Join-Path ([IO.Path]::GetTempPath()) ('settee-desktop-'+[guid]::NewGuid().ToString('N'))
$old=$env:LOCALAPPDATA
$app=$null
try {
    $env:LOCALAPPDATA=Join-Path $temp 'data'
    $stage=Join-Path $temp 'app'
    New-Item -ItemType Directory -Force -Path $env:LOCALAPPDATA,$stage | Out-Null
    Copy-Item (Join-Path $build 'desktop\*') -Destination $stage -Recurse -Force
    Copy-Item (Join-Path $root 'src\*') -Destination $stage -Recurse -Force
    Copy-Item (Join-Path $root 'docs') -Destination (Join-Path $stage 'web') -Recurse -Force
    # Use two synthetic Win32 clients via the real plugin launch path.
    $xbox=Join-Path $stage 'Greenlight.exe';$pc=Join-Path $stage 'GeForceNOW.exe'
    Copy-Item (Join-Path $build 'Settee.WindowTestHost.exe') $xbox
    Copy-Item (Join-Path $build 'Settee.WindowTestHost.exe') $pc
    $dataDir=Join-Path $env:LOCALAPPDATA 'Settee';New-Item -ItemType Directory -Force $dataDir | Out-Null
    @{schemaVersion=2;theme='arcade';windowMode=$mode;sources=@(@{id='xbox';name='Xbox test';adapter='greenlight';settings=@{executablePath=$xbox;consoleId='';borderless=$true}},@{id='pc';name='PC test';adapter='geforcenow';settings=@{executablePath=$pc;autoDetect=$true;timeoutMinutes=1}});profiles=@(@{id='together';name='Desktop test';layout='side';ratio=50;panes=@('xbox','pc')});defaultProfileId='together'} | ConvertTo-Json -Depth 8 | Set-Content (Join-Path $dataDir 'workspace.json') -Encoding UTF8
    $marker=Join-Path $temp 'ready' 
    $app=Start-Process (Join-Path $stage 'Settee.exe') -ArgumentList @('--smoke',('"'+$marker+'"')) -PassThru
    $until=(Get-Date).AddSeconds(50)
    while(-not(Test-Path $marker) -and (Get-Date) -lt $until){if($app.HasExited){break};Start-Sleep -Milliseconds 250}
    if(-not(Test-Path $marker)){
        $log=Join-Path $env:LOCALAPPDATA 'Settee\launcher.log'
        if(Test-Path $log){Get-Content $log | Write-Host}
        throw 'Desktop WebView2 did not render the default profile and embed both synthetic clients.'
    }
    $app.Refresh()
    if(-not $app.CloseMainWindow()){throw 'Desktop window did not accept close.'}
    if(-not $app.WaitForExit(10000)){throw 'Desktop window did not close.'}
    $until=(Get-Date).AddSeconds(10)
    do {
        $remaining=@(Get-Process -Name 'GeForceNOW','Greenlight' -ErrorAction SilentlyContinue | Where-Object {try{$_.Path -like "$stage*"}catch{$false}})
        if(-not $remaining.Count){break};Start-Sleep -Milliseconds 200
    } until ((Get-Date) -ge $until)
    if($remaining.Count){throw 'Closing the desktop did not close its synthetic clients.'}
    Write-Host "Native desktop mode $mode rendered the default profile, launched both clients, revealed the Windows menu using Escape, navigated to settings, resumed fullscreen and closed both clients." 
} finally {
    if($app -and -not $app.HasExited){$app.Kill()}
    Get-Process -Name 'GeForceNOW','Greenlight' -ErrorAction SilentlyContinue | Where-Object {try{$_.Path -like "$stage*"}catch{$false}} | Stop-Process -Force -ErrorAction SilentlyContinue
    $env:LOCALAPPDATA=$old
    Remove-Item -LiteralPath $temp -Recurse -Force -ErrorAction SilentlyContinue
}

}
