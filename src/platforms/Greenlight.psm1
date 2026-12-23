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
            param($Settings)
            if ($Settings.consoleId) { "--connect=$($Settings.consoleId)" }
        }
        MatchesProcess = { param($Name) $Name -ieq 'Greenlight' }
        WindowPolicy = { param($Settings) @{Borderless=$Settings.borderless} }
        StripNativeBorder = $true
    }
}
Export-ModuleMember -Function Get-PlatformAdapter
