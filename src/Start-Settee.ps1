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


function Get-GameForeground {
    param($gameAdapter)
    $h = [Settee.Native]::GetForegroundWindow()
    if ($h -eq [IntPtr]::Zero) { return }
    [uint32]$ownerId = 0
    [void][Settee.Native]::GetWindowThreadProcessId($h, [ref]$ownerId)
    $owner = Get-Process -Id $ownerId -ErrorAction SilentlyContinue
    if (-not $owner -or -not (& $gameAdapter.MatchesProcess $owner.ProcessName)) { return }
    $titleText = New-Object System.Text.StringBuilder 512
    [void][Settee.Native]::GetWindowText($h, $titleText, $titleText.Capacity)
    $rect = New-Object 'Settee.Native+RECT'
    if (-not [Settee.Native]::GetWindowRect($h, [ref]$rect)) { return }
    [pscustomobject]@{ Handle = $h; Title = $titleText.ToString(); Rect = $rect; Name = $owner.ProcessName }
}

function Set-GamePane {
    param([IntPtr]$Handle,$Pane)
    $pane = $Pane
    $x = $pane.X
    $w = $pane.Width
    $right = $x + $w
    $y=$pane.Y; $bottom=$y+$pane.Height
    Write-LaunchLog "Target game pane: $x,$y $w x $($pane.Height)"
    # Unlike Greenlight, GFN already uses a borderless game window.
    # Do not alter its style or topmost flag.
    if ([Settee.Native]::IsZoomed($Handle)) {
        [void][Settee.Native]::ShowWindowAsync($Handle, 9)
        Start-Sleep -Milliseconds 250
    }
    $settled = 0
    $until = (Get-Date).AddSeconds(15)
    while ((Get-Date) -lt $until) {
        if (-not [Settee.Native]::IsWindow($Handle)) {
            throw "GeForce NOW recreated its window. Run the launcher again with your game open."
        }
        $r = New-Object 'Settee.Native+RECT'
        $valid = [Settee.Native]::GetWindowRect($Handle, [ref]$r)
        if ($valid -and [Math]::Abs($r.Left - $x) -le 3 -and
            [Math]::Abs($r.Top - $y) -le 3 -and
            [Math]::Abs($r.Right - $right) -le 3 -and
            [Math]::Abs($r.Bottom - $bottom) -le 3) {
            $settled++
            if ($settled -ge 30) {
                Write-LaunchLog "Game positioned: $x,$y $w x $($pane.Height) physical pixels."
                return
            }
        } else {
            $settled = 0
            # SWP_NOZORDER | SWP_NOACTIVATE: position only; no focus stealing.
            $ok = [Settee.Native]::SetWindowPos($Handle, [IntPtr]::Zero, $x, $y, $w, $pane.Height, 0x14)
            if (-not $ok) { throw "Windows rejected GeForce NOW's window position." }
        }
        Start-Sleep -Milliseconds 100
    }
    throw "GeForce NOW did not retain the right-hand position. Try again once the game has loaded."
}

function Wait-GfnGameAndPosition {
    param($Entry,$gameAdapter)
    $previousDpi = [Settee.Native]::SetThreadDpiAwarenessContext([IntPtr](-4))
    if ($previousDpi -eq [IntPtr]::Zero) { throw "Could not establish physical-pixel DPI coordinates." }
    try {
        $width = [Settee.Native]::GetSystemMetrics(0)
        $height = [Settee.Native]::GetSystemMetrics(1)
        Write-Host ''
        Write-Host 'Start your game in GeForce NOW. Waiting for its game window...'
        Write-Host 'If automatic detection does not work, press Ctrl+Alt+F10 INSIDE the game.'
        $windowPolicy=& $gameAdapter.WindowPolicy $Entry.Source.settings
        $until = (Get-Date).AddMinutes($windowPolicy.TimeoutMinutes)
        $pane = @(Get-SetteePaneRects $width $height $launchPlan.Profile)[$Entry.Index]
        Write-LaunchLog "Display detected: $width x $height physical pixels."
        $candidate = [IntPtr]::Zero
        $stable = 0
        $seenWindowedHome = $false
        while ((Get-Date) -lt $until) {
            $window = Get-GameForeground $gameAdapter
            if ($window) {
                $r = $window.Rect
                $full = ($r.Left -le 8 -and $r.Left -ge -16 -and
                         $r.Top -le 8 -and $r.Top -ge -16 -and
                         $r.Right -ge ($width - 8) -and
                         $r.Bottom -ge ($height - 8))
                $zoomed = [Settee.Native]::IsZoomed($window.Handle)
                if ((& $gameAdapter.IsHomeWindow $window) -and (-not $full -or $zoomed)) { $seenWindowedHome = $true }
                $hotkey = (([Settee.Native]::GetAsyncKeyState(0x11) -band 0x8000) -ne 0) -and
                          (([Settee.Native]::GetAsyncKeyState(0x12) -band 0x8000) -ne 0) -and
                          (([Settee.Native]::GetAsyncKeyState(0x79) -band 0x8000) -ne 0)
                # Only auto-position a full-screen foreground GFN window,
                # not its ordinary maximized/home window. Hotkey is explicit fallback.
                $auto = $windowPolicy.AutoDetect -and (& $gameAdapter.TestGameWindow $window $full $zoomed $seenWindowedHome)
                if ($hotkey -or $auto) {
                    if ($candidate -eq $window.Handle) { $stable++ }
                    else { $candidate = $window.Handle; $stable = 1 }
                    if ($hotkey -or $stable -ge 15) {
                        Write-LaunchLog "Positioning game window: $($window.Name) [$($window.Rect.Left),$($window.Rect.Top),$($window.Rect.Right),$($window.Rect.Bottom)]"
                        try {
                            Set-GamePane -Handle $window.Handle -Pane $pane
                            # The streamer can recreate its window during the initial game transition.
                            # Confirm the original handle is still active before completing.
                            if ([Settee.Native]::IsWindow($window.Handle)) { return }
                        } catch {
                            Write-LaunchLog ("Position attempt failed: " + $_.Exception.Message)
                            Write-Host 'Refocus the loaded game and press Ctrl+Alt+F10 to retry.'
                        }
                        $stable=0; $candidate=[IntPtr]::Zero
                        Start-Sleep -Milliseconds 500
                    }
                } else { $stable = 0; $candidate = [IntPtr]::Zero }
            } else { $stable = 0; $candidate = [IntPtr]::Zero }
            Start-Sleep -Milliseconds 100
        }
        throw "No GeForce NOW game detected before the configured timeout. Run again and use Ctrl+Alt+F10 with the game focused."
    }
    finally { [void][Settee.Native]::SetThreadDpiAwarenessContext($previousDpi) }
}

function Start-SourceClient($Source,$Adapter,[switch]$SignIn) {
    $cfg[$Source.id]=[string]$Source.settings.executablePath
    $path=Resolve-Application $Source.id $Adapter.ExecutableName @(& $Adapter.CandidatePaths $PSScriptRoot)
    $Source.settings.executablePath=$path
    Save-SetteeWorkspace $workspace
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
    if (Get-Process -Name 'GFNWindowMover' -ErrorAction SilentlyContinue) { throw 'Exit Window Mover before launching Settee.' }
    $entries=@($launchPlan.Entries | Sort-Object @{Expression={if($_.Role -eq 'video'){0}else{1}}})
    $states=@(Invoke-SetteeSourceLaunch -Entries $entries -Start {
        param($entry)
        $adapter=Get-SetteePlatform -Id $entry.Source.adapter
        Write-LaunchLog "Starting $($entry.Source.name)."
        Start-SourceClient $entry.Source $adapter
    } -Place {
        param($entry)
        $adapter=Get-SetteePlatform -Id $entry.Source.adapter
        if ($entry.Role -eq 'game') {
            Wait-GfnGameAndPosition $entry $adapter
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
