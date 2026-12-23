# Windows PowerShell 5.1+; run as the same normal Windows user as both apps.
param([switch]$Configure)
$ErrorActionPreference = 'Stop'
$ProgressPreference = 'SilentlyContinue'
Add-Type -AssemblyName System.Windows.Forms

Import-Module (Join-Path $PSScriptRoot 'Profile.psm1') -Force
$profile = Read-CouchSplitProfile
$configDir = Get-CouchSplitDataPath
$configPath = Join-Path $configDir 'applications.json'
New-Item -ItemType Directory -Path $configDir -Force | Out-Null
$cfg = [ordered]@{ Greenlight = ''; GeForceNow = '' }
$legacyPath = Join-Path $env:LOCALAPPDATA 'Xbox-GFN-SplitScreen\launcher.json'
$sourcePath = if (Test-Path -LiteralPath $configPath) { $configPath } else { $legacyPath }
if (Test-Path -LiteralPath $sourcePath) {
    $saved = Get-Content -LiteralPath $sourcePath -Raw | ConvertFrom-Json
    foreach ($key in @($cfg.Keys)) {
        if ($saved.PSObject.Properties[$key]) { $cfg[$key] = [string]$saved.$key }
    }
}

if (-not ('CouchSplit.Native' -as [type])) {
Add-Type @'
using System;
using System.Runtime.InteropServices;
using System.Text;
namespace CouchSplit {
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
function Set-GreenlightPane {
    param([IntPtr]$Handle)
    $previousDpi = [CouchSplit.Native]::SetThreadDpiAwarenessContext([IntPtr](-4))
    if ($previousDpi -eq [IntPtr]::Zero) {
        throw "Could not establish physical-pixel DPI coordinates."
    }
    try {
        # Primary screen, suitable for the duplicated 4K TV/monitor setup.
        $width = [CouchSplit.Native]::GetSystemMetrics(0)
        $height = [CouchSplit.Native]::GetSystemMetrics(1)
        $pane = (Get-CouchSplitLayout -Width $width -Height $height -Profile $profile).Xbox
        if ($width -lt 800 -or $height -lt 600) { throw "Unexpected display dimensions." }
        if ([CouchSplit.Native]::IsZoomed($Handle) -or [CouchSplit.Native]::IsIconic($Handle)) {
            [void][CouchSplit.Native]::ShowWindowAsync($Handle, 9)
            Start-Sleep -Milliseconds 250
        }
        $old = [CouchSplit.Native]::GetWindowLong($Handle, -16)
        if ($old -eq 0) { throw "Could not read Greenlight window style." }
        $new = if ($profile.borderlessXbox) { $old -band (-bnot 0x00CF0000) } else { $old }
        if ($new -ne $old) { [void][CouchSplit.Native]::SetWindowLong($Handle, -16, $new) }
        # FRAMECHANGED | NOACTIVATE | NOZORDER, move and resize only Greenlight.
        $ok = [CouchSplit.Native]::SetWindowPos($Handle, [IntPtr]::Zero, $pane.X, $pane.Y, $pane.Width, $pane.Height, 0x34)
        if (-not $ok) { throw "Windows rejected Greenlight's position change." }
        $after = [CouchSplit.Native]::GetWindowLong($Handle, -16)
        if ($profile.borderlessXbox -and ($after -band 0x00C40000) -ne 0) {
            Write-Warning "Greenlight may have restored some window borders."
        }
        Write-Host "Greenlight positioned: $($pane.X),$($pane.Y) $($pane.Width)x$($pane.Height) physical pixels."
    }
    finally { [void][CouchSplit.Native]::SetThreadDpiAwarenessContext($previousDpi) }
}


function Get-GfnForeground {
    $h = [CouchSplit.Native]::GetForegroundWindow()
    if ($h -eq [IntPtr]::Zero) { return }
    [uint32]$ownerId = 0
    [void][CouchSplit.Native]::GetWindowThreadProcessId($h, [ref]$ownerId)
    $owner = Get-Process -Id $ownerId -ErrorAction SilentlyContinue
    if (-not $owner -or $owner.ProcessName -notmatch '^GeForceNOW') { return }
    $titleText = New-Object System.Text.StringBuilder 512
    [void][CouchSplit.Native]::GetWindowText($h, $titleText, $titleText.Capacity)
    $rect = New-Object 'CouchSplit.Native+RECT'
    if (-not [CouchSplit.Native]::GetWindowRect($h, [ref]$rect)) { return }
    [pscustomobject]@{ Handle = $h; Title = $titleText.ToString(); Rect = $rect; Name = $owner.ProcessName }
}

function Set-GfnPane {
    param([IntPtr]$Handle, [int]$ScreenWidth, [int]$ScreenHeight)
    $pane = (Get-CouchSplitLayout -Width $ScreenWidth -Height $ScreenHeight -Profile $profile).Gfn
    $x = $pane.X
    $w = $pane.Width
    $right = $x + $w
    # Unlike Greenlight, GFN already uses a borderless game window.
    # Do not alter its style or topmost flag.
    if ([CouchSplit.Native]::IsZoomed($Handle)) {
        [void][CouchSplit.Native]::ShowWindowAsync($Handle, 9)
        Start-Sleep -Milliseconds 250
    }
    $settled = 0
    $until = (Get-Date).AddSeconds(15)
    while ((Get-Date) -lt $until) {
        if (-not [CouchSplit.Native]::IsWindow($Handle)) {
            throw "GeForce NOW recreated its window. Run the launcher again with your game open."
        }
        $r = New-Object 'CouchSplit.Native+RECT'
        $valid = [CouchSplit.Native]::GetWindowRect($Handle, [ref]$r)
        if ($valid -and [Math]::Abs($r.Left - $x) -le 3 -and
            [Math]::Abs($r.Top) -le 3 -and
            [Math]::Abs($r.Right - $right) -le 3 -and
            [Math]::Abs($r.Bottom - $ScreenHeight) -le 3) {
            $settled++
            if ($settled -ge 30) {
                Write-Host "GeForce NOW positioned at ${x},0: ${w}x${ScreenHeight} physical pixels."
                return
            }
        } else {
            $settled = 0
            # SWP_NOZORDER | SWP_NOACTIVATE: position only; no focus stealing.
            $ok = [CouchSplit.Native]::SetWindowPos($Handle, [IntPtr]::Zero, $x, 0, $w, $ScreenHeight, 0x14)
            if (-not $ok) { throw "Windows rejected GeForce NOW's window position." }
        }
        Start-Sleep -Milliseconds 100
    }
    throw "GeForce NOW did not retain the right-hand position. Try again once the game has loaded."
}

function Wait-GfnGameAndPosition {
    $previousDpi = [CouchSplit.Native]::SetThreadDpiAwarenessContext([IntPtr](-4))
    if ($previousDpi -eq [IntPtr]::Zero) { throw "Could not establish physical-pixel DPI coordinates." }
    try {
        $width = [CouchSplit.Native]::GetSystemMetrics(0)
        $height = [CouchSplit.Native]::GetSystemMetrics(1)
        Write-Host ''
        Write-Host 'Start your game in GeForce NOW. Waiting for its game window...'
        Write-Host 'If automatic detection does not work, press Ctrl+Alt+F10 INSIDE the game.'
        $until = (Get-Date).AddMinutes($profile.timeoutMinutes)
        $candidate = [IntPtr]::Zero
        $stable = 0
        $seenWindowedHome = $false
        while ((Get-Date) -lt $until) {
            $window = Get-GfnForeground
            if ($window) {
                $r = $window.Rect
                $full = ($r.Left -le 8 -and $r.Left -ge -16 -and
                         $r.Top -le 8 -and $r.Top -ge -16 -and
                         $r.Right -ge ($width - 8) -and
                         $r.Bottom -ge ($height - 8))
                $zoomed = [CouchSplit.Native]::IsZoomed($window.Handle)
                $generic = [string]::IsNullOrWhiteSpace($window.Title) -or
                           $window.Title -match '^(NVIDIA\s+)?GeForce\s*NOW\s*$'
                if ($generic -and (-not $full -or $zoomed)) { $seenWindowedHome = $true }
                $hotkey = (([CouchSplit.Native]::GetAsyncKeyState(0x11) -band 0x8000) -ne 0) -and
                          (([CouchSplit.Native]::GetAsyncKeyState(0x12) -band 0x8000) -ne 0) -and
                          (([CouchSplit.Native]::GetAsyncKeyState(0x79) -band 0x8000) -ne 0)
                # Only auto-position a full-screen foreground GFN window,
                # not its ordinary maximized/home window. Hotkey is explicit fallback.
                $auto = $profile.autoDetectGame -and $full -and (-not $zoomed) -and
                        ((-not $generic) -or $seenWindowedHome -or ($window.Name -match 'Streamer'))
                if ($hotkey -or $auto) {
                    if ($candidate -eq $window.Handle) { $stable++ }
                    else { $candidate = $window.Handle; $stable = 1 }
                    if ($hotkey -or $stable -ge 15) {
                        Write-Host "Positioning GeForce NOW: $($window.Title)"
                        Set-GfnPane -Handle $window.Handle -ScreenWidth $width -ScreenHeight $height
                        return
                    }
                } else { $stable = 0; $candidate = [IntPtr]::Zero }
            } else { $stable = 0; $candidate = [IntPtr]::Zero }
            Start-Sleep -Milliseconds 100
        }
        throw "No GeForce NOW game detected before the configured timeout. Run again and use Ctrl+Alt+F10 with the game focused."
    }
    finally { [void][CouchSplit.Native]::SetThreadDpiAwarenessContext($previousDpi) }
}

try {
    Write-Host 'CouchSplit | Xbox + GeForce NOW' -ForegroundColor Cyan
    Write-Host 'Direct positioning; no Window Mover required.'
    if (Get-Process -Name 'GFNWindowMover' -ErrorAction SilentlyContinue) {
        throw 'Window Mover is still running. Click Disable, then Program > Exit, and restart this launcher.'
    }
    $cfg.Greenlight = Resolve-Application 'Greenlight' 'Greenlight' @(
        (Join-Path $env:LOCALAPPDATA 'Programs\Greenlight\Greenlight.exe'),
        (Join-Path $env:ProgramFiles 'Greenlight\Greenlight.exe'),
        (Join-Path $PSScriptRoot 'Greenlight.exe')
    )
    $cfg.GeForceNow = Resolve-Application 'GeForceNow' 'GeForceNOW' @(
        (Join-Path $env:LOCALAPPDATA 'NVIDIA Corporation\GeForceNOW\CEF\GeForceNOW.exe'),
        (Join-Path $env:LOCALAPPDATA 'NVIDIA Corporation\GeForceNOW\GeForceNOW.exe'),
        (Join-Path $env:ProgramFiles 'NVIDIA Corporation\GeForceNOW\CEF\GeForceNOW.exe')
    )
    $cfg | ConvertTo-Json | Set-Content -LiteralPath $configPath -Encoding UTF8
    Save-CouchSplitProfile $profile
    $green = Get-RunningWindow 'Greenlight'
    if (-not $green) {
        $argsList = @()
        if ($profile.xboxConsoleId) { $argsList += "--connect=$($profile.xboxConsoleId)" }
        if ($argsList.Count) {
            Start-Process -FilePath $cfg.Greenlight -ArgumentList $argsList
        } else {
            Start-Process -FilePath $cfg.Greenlight
        }
        Write-Host 'Waiting for Greenlight...'
        $until = (Get-Date).AddSeconds(45)
        do {
            Start-Sleep -Milliseconds 500
            $green = Get-RunningWindow 'Greenlight'
        } until ($green -or (Get-Date) -ge $until)
    }
    if (-not $green) { throw 'Greenlight did not open a visible window within 45 seconds.' }
    Set-GreenlightPane -Handle $green.MainWindowHandle

    if (-not $profile.xboxConsoleId) {
        Write-Host 'Select your Xbox and start the stream in Greenlight when ready.'
    }
    if (-not (Get-Process -Name 'GeForceNOW' -ErrorAction SilentlyContinue)) {
        Start-Process -FilePath $cfg.GeForceNow
    }
    Wait-GfnGameAndPosition
    # Reapply left positioning after game startup without changing GFN focus.
    $green = Get-RunningWindow 'Greenlight'
    if ($green) { Set-GreenlightPane -Handle $green.MainWindowHandle }
    Write-Host 'Ready. Closing launcher; both game windows remain open.' -ForegroundColor Green
    exit 0
}
catch {
    Write-Host ''
    Write-Host $_.Exception.Message -ForegroundColor Red
    [void](Read-Host 'Press Enter to close')
    exit 1
}
