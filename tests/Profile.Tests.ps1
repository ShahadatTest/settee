$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $PSScriptRoot
Import-Module (Join-Path $root 'src\Profile.psm1') -Force
function Assert($Condition,[string]$Message) { if (-not $Condition) { throw $Message } }
function Reject($Value) {
    $failed = $false
    try { ConvertTo-SetteeProfile $Value | Out-Null } catch { $failed = $true }
    Assert $failed 'Invalid profile unexpectedly accepted.'
}
$default = Get-SetteeDefaults
$p = ConvertTo-SetteeProfile $default
$l = Get-SetteeLayout -Width 3840 -Height 2160 -Profile $p
Assert ($l.Xbox.X -eq 0 -and $l.Xbox.Width -eq 1920 -and $l.Gfn.X -eq 1920 -and $l.Gfn.Height -eq 2160) '4K layout mismatch.'
$p = ConvertTo-SetteeProfile @{ leftPercent=40; xboxSide='right' }
$l = Get-SetteeLayout -Width 3441 -Height 1440 -Profile $p
Assert ($l.Gfn.Width -eq 1376 -and $l.Xbox.X -eq 1376 -and ($l.Gfn.Width + $l.Xbox.Width) -eq 3441) 'Uneven flipped layout mismatch.'
Reject @{ schemaVersion=2 }
Reject @{ xboxConsoleId='--fullscreen' }
Reject @{ leftPercent=10 }
Reject @{ leftPercent='50' }
Reject @{ borderlessXbox='true' }
Reject @{ timeoutMinutes=61 }
Reject @{ xboxSide='top' }
Reject @{ videoPlatform='untrusted' }
Import-Module (Join-Path $root 'src\Platforms.psm1') -Force
$video = Get-SetteePlatform -Id greenlight -Role video
$game = Get-SetteePlatform -Id geforcenow -Role game
Assert ((& $video.MatchesProcess 'Greenlight') -and (-not (& $game.MatchesProcess 'unrelated'))) 'Platform matching failed.'
Assert ((@(& $video.LaunchArguments @{xboxConsoleId='F4000C7189B1AD52'})[0]) -eq '--connect=F4000C7189B1AD52') 'Greenlight launch argument failed.'
Assert (& $game.TestGameWindow @{Title='Dune: Awakening';Name='GeForceNOW'} $true $false $false) 'Game plugin detection failed.'
foreach ($f in Get-ChildItem (Join-Path $root 'src') -Recurse -File | Where-Object Extension -in '.ps1','.psm1') {
    $tokens = $null; $errors = $null
    [System.Management.Automation.Language.Parser]::ParseFile($f.FullName,[ref]$tokens,[ref]$errors) | Out-Null
    Assert ($errors.Count -eq 0) ("Parser errors in " + $f.Name + ": " + ($errors.Message -join '; '))
}
# Compile the P/Invoke declarations without moving any real windows.
$scriptText = Get-Content -LiteralPath (Join-Path $root 'src\Start-Settee.ps1') -Raw
$match = [regex]::Match($scriptText,"(?s)Add-Type @'\r?\n(.*?)\r?\n'@")
Assert $match.Success 'Unable to find native interop declarations.'
Add-Type -TypeDefinition $match.Groups[1].Value
Assert ('Settee.Native' -as [type]) 'Native interop type failed to compile.'
Write-Host 'PowerShell profile, geometry, parser and interop compilation checks passed.'
