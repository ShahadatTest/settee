# Interactive cloud gaming platform adapter. GeForce NOW is separately installed.
function Get-PlatformAdapter {
    @{
        Id = 'geforcenow'
        DisplayName = 'GeForce NOW'
        Role = 'game'
        ProcessName = 'GeForceNOW'
        ExecutableName = 'GeForceNOW'
        CandidatePaths = {
            param($launcherRoot)
            @(
                (Join-Path $env:LOCALAPPDATA 'NVIDIA Corporation\GeForceNOW\CEF\GeForceNOW.exe'),
                (Join-Path $env:LOCALAPPDATA 'NVIDIA Corporation\GeForceNOW\GeForceNOW.exe'),
                (Join-Path $env:ProgramFiles 'NVIDIA Corporation\GeForceNOW\CEF\GeForceNOW.exe')
            )
        }
        LaunchArguments = { param($Profile) }
        MatchesProcess = { param($Name) $Name -match '^GeForceNOW' }
        IsHomeWindow = {
            param($Window)
            [string]::IsNullOrWhiteSpace($Window.Title) -or $Window.Title -match '^(NVIDIA\s+)?GeForce\s*NOW\s*$'
        }
        TestGameWindow = {
            param($Window,$Full,$Zoomed,$SeenWindowedHome)
            $generic = [string]::IsNullOrWhiteSpace($Window.Title) -or $Window.Title -match '^(NVIDIA\s+)?GeForce\s*NOW\s*$'
            $Full -and (-not $Zoomed) -and ((-not $generic) -or $SeenWindowedHome -or ($Window.Name -match 'Streamer'))
        }
        WindowPolicy = { param($Settings) @{AutoDetect=$Settings.autoDetect;TimeoutMinutes=$Settings.timeoutMinutes} }
        StripNativeBorder = $false
    }
}
Export-ModuleMember -Function Get-PlatformAdapter
