$ErrorActionPreference='Stop'
$root=Split-Path -Parent $PSScriptRoot
$build=Join-Path $root 'build\native'
$csc=Join-Path $env:WINDIR 'Microsoft.NET\Framework64\v4.0.30319\csc.exe'
& $csc /nologo /target:exe /reference:System.Windows.Forms.dll /reference:System.Drawing.dll "/out:$build\Settee.DockTest.exe" (Join-Path $root 'native\NativeDock.cs') (Join-Path $root 'native\DockTest.cs')
if ($LASTEXITCODE -ne 0) { throw 'Dock test compilation failed.' }
& (Join-Path $build 'Settee.DockTest.exe') (Join-Path $build 'Settee.WindowTestHost.exe')
if ($LASTEXITCODE -ne 0) { throw 'Dock test failed.' }
# Exercise the actual packaged WebView2 desktop window, not a regular browser.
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
    $marker=Join-Path $temp 'ready'
    $app=Start-Process (Join-Path $stage 'Settee.exe') -ArgumentList @('--smoke',('"'+$marker+'"')) -PassThru
    $until=(Get-Date).AddSeconds(50)
    while(-not(Test-Path $marker) -and (Get-Date) -lt $until){if($app.HasExited){break};Start-Sleep -Milliseconds 250}
    if(-not(Test-Path $marker)){
        $log=Join-Path $env:LOCALAPPDATA 'Settee\launcher.log'
        if(Test-Path $log){Get-Content $log | Write-Host}
        throw 'Desktop WebView2 never rendered the default profile.'
    }
    $app.Refresh()
    if(-not $app.CloseMainWindow()){throw 'Desktop window did not accept close.'}
    if(-not $app.WaitForExit(10000)){throw 'Desktop window did not close.'}
    Write-Host 'Native desktop WebView2 rendered the default profile and shut down.'
} finally {
    if($app -and -not $app.HasExited){$app.Kill()}
    $env:LOCALAPPDATA=$old
    Remove-Item -LiteralPath $temp -Recurse -Force -ErrorAction SilentlyContinue
}
