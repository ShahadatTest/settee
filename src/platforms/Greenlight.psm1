# Video-display platform adapter. Greenlight remains independently installed.
function Get-PlatformAdapter {
    @{
        Id = 'greenlight'
        DisplayName = 'Greenlight'
        Role = 'video'
        ProcessName = 'Greenlight'
        ExecutableName = 'Greenlight'
        CandidatePaths = {
            param($launcherRoot)
            @(
                (Join-Path $env:LOCALAPPDATA 'Programs\Greenlight\Greenlight.exe'),
                (Join-Path $env:ProgramFiles 'Greenlight\Greenlight.exe'),
                (Join-Path $launcherRoot 'Greenlight.exe')
            )
        }
        LaunchArguments = {
            param($Profile)
            if ($Profile.xboxConsoleId) { "--connect=$($Profile.xboxConsoleId)" }
        }
        MatchesProcess = { param($Name) $Name -ieq 'Greenlight' }
        StripNativeBorder = $true
    }
}
Export-ModuleMember -Function Get-PlatformAdapter
