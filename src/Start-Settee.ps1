# Windows PowerShell 5.1+; run as the same normal Windows user as both apps.
param([switch]$Configure,[string]$ProfileId,[string]$SetupSource)
$ErrorActionPreference = 'Stop'
if ($Configure) { & (Join-Path $PSScriptRoot 'Configure-Settee.ps1'); exit $LASTEXITCODE }
$ProgressPreference = 'SilentlyContinue'
Add-Type -AssemblyName System.Windows.Forms
Import-Module (Join-Path $PSScriptRoot 'Platforms.psm1') -Force
Import-Module (Join-Path $PSScriptRoot 'Workspace.psm1') -Force
Import-Module (Join-Path $PSScriptRoot 'Launch.psm1') -Force
$workspace = Read-SetteeWorkspace
if (-not $ProfileId) { $ProfileId=$workspace.defaultProfileId }
$cfg = @{}
$logPath=Join-Path $env:LOCALAPPDATA 'Settee\launcher.log'
New-Item -ItemType Directory -Force -Path (Split-Path -Parent $logPath) | Out-Null
function Write-LaunchLog([string]$Message) {
    Write-Host $Message
    try { Add-Content -LiteralPath $logPath -Value ("{0:s} {1}" -f (Get-Date),$Message) -Encoding UTF8 } catch {}
}
if (Test-Path $logPath) { if ((Get-Item $logPath).Length -gt 1048576) { Clear-Content $logPath } }

if (-not ('Settee.Native' -as [type])) {
Add-Type @'
using System;
using System.Runtime.InteropServices;
using System.Text;
namespace Settee {
 public static class Native {
  [DllImport("user32.dll", SetLastError=true)]
  public static extern IntPtr SetThreadDpiAwarenessContext(IntPtr value);
  [DllImport("user32.dll")]
  public static extern int GetSystemMetrics(int index);
  [DllImport("user32.dll", EntryPoint="GetWindowLongW", SetLastError=true)]
  public static extern int GetWindowLong(IntPtr h, int index);
  [DllImport("user32.dll", EntryPoint="SetWindowLongW", SetLastError=true)]
  public static extern int SetWindowLong(IntPtr h, int index, int value);
  [DllImport("user32.dll", SetLastError=true)]
  public static extern bool SetWindowPos(IntPtr h, IntPtr after, int x, int y, int w, int ht, uint flags);
  [StructLayout(LayoutKind.Sequential)]
  public struct RECT { public int Left, Top, Right, Bottom; }
  [DllImport("user32.dll", SetLastError=true)]
  public static extern bool GetWindowRect(IntPtr h, out RECT rect);
  [DllImport("user32.dll")]
  public static extern IntPtr GetForegroundWindow();
  [DllImport("user32.dll")]
  public static extern uint GetWindowThreadProcessId(IntPtr h, out uint processId);
  [DllImport("user32.dll", CharSet=CharSet.Unicode)]
  public static extern int GetWindowText(IntPtr h, StringBuilder text, int max);
  [DllImport("user32.dll")]
  public static extern short GetAsyncKeyState(int key);
  [DllImport("user32.dll")]
  public static extern bool IsWindow(IntPtr h);
  [DllImport("user32.dll")]
  public static extern bool IsZoomed(IntPtr h);
  [DllImport("user32.dll")]
  public static extern bool IsIconic(IntPtr h);
  [DllImport("user32.dll")]
  public static extern bool ShowWindowAsync(IntPtr h, int command);
 }
}
'@
}

function Get-RunningWindow {
    param([string]$Name)
    Get-Process -Name $Name -ErrorAction SilentlyContinue |
        Where-Object { $_.MainWindowHandle -ne 0 } |
        Select-Object -First 1
}
function Find-Application {
    param([string]$Name, [string[]]$Candidates)
    $running = Get-RunningWindow $Name
    if ($running) {
        try { if (Test-Path -LiteralPath $running.Path -PathType Leaf) { return $running.Path } } catch {}
    }
    foreach ($candidate in $Candidates) {
        if ($candidate -and (Test-Path -LiteralPath $candidate -PathType Leaf)) {
            return (Get-Item -LiteralPath $candidate).FullName
        }
    }
    $shell = New-Object -ComObject WScript.Shell
    $shortcutRoots = @(
        [Environment]::GetFolderPath('Programs'),
        [Environment]::GetFolderPath('CommonPrograms'),
        [Environment]::GetFolderPath('DesktopDirectory'),
        [Environment]::GetFolderPath('CommonDesktopDirectory')
    )
    foreach ($root in $shortcutRoots) {
        if (-not $root -or -not (Test-Path -LiteralPath $root)) { continue }
        foreach ($lnk in @(Get-ChildItem -LiteralPath $root -Filter '*.lnk' -Recurse -File -ErrorAction SilentlyContinue)) {
            try {
                $target = $shell.CreateShortcut($lnk.FullName).TargetPath
                if ($target -and [IO.Path]::GetFileName($target) -ieq "$Name.exe" -and
                    (Test-Path -LiteralPath $target -PathType Leaf)) { return $target }
            } catch {}
        }
    }
    return $null
}
function Resolve-Application {
    param([string]$Key, [string]$Exe, [string[]]$Candidates)
    $selected = $null
    if (-not $Configure -and $cfg[$Key] -and [IO.Path]::GetFileName($cfg[$Key]) -ieq "$Exe.exe" -and (Test-Path -LiteralPath $cfg[$Key] -PathType Leaf)) {
        return $cfg[$Key]
    }
    if (-not $Configure) {
        $selected = Find-Application -Name $Exe -Candidates $Candidates
    }
    if (-not $selected) {
        Write-Host "Please locate $Exe.exe in the file picker."
        $picker = New-Object System.Windows.Forms.OpenFileDialog
        $picker.Title = "Locate $Exe.exe"
        $picker.Filter = "Application ($Exe.exe)|$Exe.exe|Windows executable (*.exe)|*.exe"
        $picker.CheckFileExists = $true
        if ($cfg[$Key] -and (Test-Path -LiteralPath $cfg[$Key] -PathType Leaf)) {
            $picker.InitialDirectory = Split-Path -Parent $cfg[$Key]
        }
        if ($picker.ShowDialog() -ne [System.Windows.Forms.DialogResult]::OK) {
            throw "Setup cancelled. No applications were launched."
        }
        $selected = $picker.FileName
        $picker.Dispose()
        if ([IO.Path]::GetFileName($selected) -ine "$Exe.exe") {
            throw "Please select the actual $Exe.exe executable, not an installer or shortcut."
        }
    }
    return $selected
}
function Set-VideoPane {
    param([IntPtr]$Handle,[int]$Index,$Source,$Adapter)
    $previousDpi = [Settee.Native]::SetThreadDpiAwarenessContext([IntPtr](-4))
    if ($previousDpi -eq [IntPtr]::Zero) {
        throw "Could not establish physical-pixel DPI coordinates."
    }
    try {
        # Primary screen, suitable for the duplicated 4K TV/monitor setup.
        $width = [Settee.Native]::GetSystemMetrics(0)
        $height = [Settee.Native]::GetSystemMetrics(1)
        $pane = @(Get-SetteePaneRects $width $height $launchPlan.Profile)[$Index]
        $windowPolicy=& $Adapter.WindowPolicy $Source.settings
        if ($width -lt 800 -or $height -lt 600) { throw "Unexpected display dimensions." }
        if ([Settee.Native]::IsZoomed($Handle) -or [Settee.Native]::IsIconic($Handle)) {
            [void][Settee.Native]::ShowWindowAsync($Handle, 9)
            Start-Sleep -Milliseconds 250
        }
        $old = [Settee.Native]::GetWindowLong($Handle, -16)
        if ($old -eq 0) { throw "Could not read Greenlight window style." }
        $new = if ($windowPolicy.Borderless -and $Adapter.StripNativeBorder) { $old -band (-bnot 0x00CF0000) } else { $old }
        if ($new -ne $old) { [void][Settee.Native]::SetWindowLong($Handle, -16, $new) }
        # FRAMECHANGED | NOACTIVATE | NOZORDER, move and resize only Greenlight.
        $ok = [Settee.Native]::SetWindowPos($Handle, [IntPtr]::Zero, $pane.X, $pane.Y, $pane.Width, $pane.Height, 0x34)
        if (-not $ok) { throw "Windows rejected Greenlight's position change." }
        $after = [Settee.Native]::GetWindowLong($Handle, -16)
        if ($windowPolicy.Borderless -and $Adapter.StripNativeBorder -and ($after -band 0x00C40000) -ne 0) {
            Write-Warning "Greenlight may have restored some window borders."
        }
        Write-Host "Greenlight positioned: $($pane.X),$($pane.Y) $($pane.Width)x$($pane.Height) physical pixels."
    }
    finally { [void][Settee.Native]::SetThreadDpiAwarenessContext($previousDpi) }
}


function Start-GfnWindowMover {
    param($Entry,$gameAdapter)
    $mover=Join-Path $PSScriptRoot 'Settee.WindowMover.exe'
    if (-not (Test-Path -LiteralPath $mover -PathType Leaf)) {
        $mover=Join-Path (Split-Path -Parent $PSScriptRoot) 'build\native\Settee.WindowMover.exe'
    }
    if (-not (Test-Path -LiteralPath $mover -PathType Leaf)) { throw 'Settee.WindowMover.exe is missing. Reinstall Settee from its installer or run scripts\Build-Native.ps1 from source.' }
    $previousDpi=[Settee.Native]::SetThreadDpiAwarenessContext([IntPtr](-4))
    if ($previousDpi -eq [IntPtr]::Zero) { throw 'Could not establish physical-pixel DPI coordinates.' }
    try {
        $width=[Settee.Native]::GetSystemMetrics(0);$height=[Settee.Native]::GetSystemMetrics(1)
        $pane=@(Get-SetteePaneRects $width $height $launchPlan.Profile)[$Entry.Index]
    } finally { [void][Settee.Native]::SetThreadDpiAwarenessContext($previousDpi) }
    $policy=& $gameAdapter.WindowPolicy $Entry.Source.settings
    $timeout=[int]$policy.TimeoutMinutes*60
    $generation=[guid]::NewGuid().ToString('N')
    $dataDir=Split-Path -Parent $logPath
    $control=Join-Path $dataDir ('mover-'+$Entry.Source.adapter+'.control')
    $status=Join-Path $dataDir ('mover-'+$generation+'.status')
    # The generation file supersedes an older lock without killing unrelated processes.
    Set-Content -LiteralPath $control -Value $generation -Encoding ascii
    $arguments=@(
        '--process',$gameAdapter.ProcessName,
        '--x',$pane.X,'--y',$pane.Y,'--width',$pane.Width,'--height',$pane.Height,
        '--timeout',$timeout,'--auto',([string]$policy.AutoDetect),
        '--log',('"' + $logPath + '"'),'--status',('"' + $status + '"'),
        '--control',('"' + $control + '"'),'--generation',$generation
    )
    Write-LaunchLog "Starting bundled native WindowMover for $($Entry.Source.name): $($pane.X),$($pane.Y) $($pane.Width)x$($pane.Height)."
    $worker=Start-Process -FilePath $mover -ArgumentList $arguments -PassThru
    Write-Host 'Start your game. Ctrl+Alt+F10 selects the focused game; Ctrl+Alt+F11 stops the window lock.'
    [pscustomobject]@{Worker=$worker;Status=$status;Until=(Get-Date).AddSeconds($timeout+10)}
}
function Wait-GfnGameAndPosition {
    param($Pending)
    $worker=$Pending.Worker;$status=$Pending.Status;$until=$Pending.Until
    try {
        do {
            if (Test-Path -LiteralPath $status) {
                try { $result=(Get-Content -LiteralPath $status -Raw -ErrorAction Stop).Trim() } catch { $result='' }
                if ($result -eq 'positioned') {
                    Write-LaunchLog "Native mover confirmed game pane (worker PID $($worker.Id)); background lock remains active."
                    return
                }
                if ($result -eq 'cancelled' -or $result.StartsWith('error:')) { throw "Native mover: $result" }
            }
            $worker.Refresh()
            if ($worker.HasExited) { throw "Native window mover exited with code $($worker.ExitCode). Check launcher.log." }
            Start-Sleep -Milliseconds 200
        } until ((Get-Date) -ge $until)
        throw 'Native window mover did not confirm position before timeout.'
    } finally {
        if (Test-Path -LiteralPath $status) { Remove-Item -LiteralPath $status -Force -ErrorAction SilentlyContinue }
    }
}

function Start-SourceClient($Source,$Adapter,[switch]$SignIn) {
    $cfg[$Source.id]=[string]$Source.settings.executablePath
    $path=Resolve-Application $Source.id $Adapter.ExecutableName @(& $Adapter.CandidatePaths $PSScriptRoot)
    if ($Source.settings.executablePath -ne $path) {
        $Source.settings.executablePath=$path
        $latest=Read-SetteeWorkspace
        $record=$latest.sources | Where-Object id -EQ $Source.id | Select-Object -First 1
        if ($record -and $record.adapter -eq $Source.adapter) {
            $record.settings.executablePath=$path
            Save-SetteeWorkspace $latest
        }
    }
    $running=Get-Process -Name $Adapter.ProcessName -ErrorAction SilentlyContinue
    if (-not $running) {
        $argsList=@()
        if (-not $SignIn) { $argsList=@(& $Adapter.LaunchArguments $Source.settings) }
        if ($argsList.Count) { Start-Process -FilePath $path -ArgumentList $argsList }
        else { Start-Process -FilePath $path }
    } elseif ($SignIn) {
        Write-Host 'The client is already open. Complete sign-in there.'
    }
}
try {
    if ($SetupSource) {
        $source=$workspace.sources | Where-Object id -EQ $SetupSource | Select-Object -First 1
        if (-not $source) { throw 'Source not found.' }
        $adapter=Get-SetteePlatform -Id $source.adapter
        Start-SourceClient $source $adapter -SignIn
        exit 0
    }
    $launchPlan=Get-SetteeLaunchPlan $workspace $ProfileId
    Write-LaunchLog ('Settee | '+$launchPlan.Profile.name)
    if (Get-Process -Name 'GFNWindowMover' -ErrorAction SilentlyContinue) { throw 'Exit the external GFNWindowMover before launching Settee. The bundled native mover replaces it.' }
    $entries=@($launchPlan.Entries | Sort-Object @{Expression={if($_.Role -eq 'game'){0}else{1}}})
    $pendingMovers=@{}
    $states=@(Invoke-SetteeSourceLaunch -Entries $entries -Start {
        param($entry)
        $adapter=Get-SetteePlatform -Id $entry.Source.adapter
        Write-LaunchLog "Starting $($entry.Source.name)."
        Start-SourceClient $entry.Source $adapter
    } -Prepare {
        param($entry)
        if ($entry.Role -eq 'game') {
            $adapter=Get-SetteePlatform -Id $entry.Source.adapter
            $pendingMovers[$entry.Source.id]=Start-GfnWindowMover $entry $adapter
        }
    } -Place {
        param($entry)
        $adapter=Get-SetteePlatform -Id $entry.Source.adapter
        if ($entry.Role -eq 'game') {
            Wait-GfnGameAndPosition $pendingMovers[$entry.Source.id]
        } else {
            Write-LaunchLog "Waiting up to 15 seconds for $($entry.Source.name)'s client window (not console readiness)."
            $until=(Get-Date).AddSeconds(15)
            do {
                $window=Get-RunningWindow $adapter.ProcessName
                if (-not $window) { Start-Sleep -Milliseconds 250 }
            } until ($window -or (Get-Date) -ge $until)
            if (-not $window) { throw "No visible client window; the device may be unavailable." }
            Set-VideoPane $window.MainWindowHandle $entry.Index $entry.Source $adapter
            Write-Host 'If the console is offline, the client may show a connection error. Other panes will still start.'
        }
    } -Refresh {
        param($entry)
        $adapter=Get-SetteePlatform -Id $entry.Source.adapter
        $window=Get-RunningWindow $adapter.ProcessName
        if (-not $window) { throw 'Client window closed; leaving its pane unassigned.' }
        Set-VideoPane $window.MainWindowHandle $entry.Index $entry.Source $adapter
    } -Report {
        param($entry,$stage,$message)
        Write-LaunchLog "Source '$($entry.Source.name)' $stage failed: $message. Continuing with other sources."
    })
    $placed=@($states | Where-Object Placed).Count
    $failed=@($states | Where-Object {-not $_.Placed}).Count
    if ($failed -eq 0) {
        Write-LaunchLog 'Ready. Closing launcher; game windows remain open.'
    } elseif ($placed -gt 0) {
        Write-LaunchLog "$placed pane(s) positioned; $failed source(s) unavailable. Available clients remain open."
    } else {
        throw 'No source windows were positioned. Check the diagnostic log and client availability.'
    }
    exit 0
} catch {
    Write-LaunchLog $_.Exception.Message
    Write-Host "Diagnostic log: $logPath"
    [void](Read-Host 'Press Enter to close')
    exit 1
}
