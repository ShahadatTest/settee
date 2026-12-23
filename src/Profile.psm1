Set-StrictMode -Version Latest
function Get-SetteeDefaults {
    [ordered]@{
        schemaVersion = 1
        videoPlatform = 'greenlight'
        gamePlatform = 'geforcenow'
        xboxConsoleId = ''
        leftPercent = 50
        xboxSide = 'left'
        borderlessXbox = $true
        autoDetectGame = $true
        timeoutMinutes = 20
    }
}
function ConvertTo-SetteeProfile {
    param([Parameter(Mandatory)]$InputObject)
    if ($InputObject -isnot [System.Collections.IDictionary]) {
        if ($InputObject -isnot [pscustomobject]) { throw 'Profile must be a JSON object.' }
        $map = @{}
        foreach ($prop in $InputObject.PSObject.Properties) { $map[$prop.Name] = $prop.Value }
        $InputObject = $map
    }
    $profile = Get-SetteeDefaults
    foreach ($key in @($profile.Keys)) {
        if ($InputObject.Contains($key)) { $profile[$key] = $InputObject[$key] }
    }
    if ($profile.schemaVersion -ne 1 -or $profile.schemaVersion -is [string]) { throw 'Unsupported profile version.' }
    if ($profile.videoPlatform -ne 'greenlight' -or $profile.gamePlatform -ne 'geforcenow') { throw 'Unsupported platform combination in this version.' }
    if ($profile.xboxConsoleId -isnot [string] -or $profile.xboxConsoleId -notmatch '^(|[A-Fa-f0-9]{16})$') { throw 'Xbox console ID must be blank or 16 hexadecimal characters.' }
    foreach ($field in @('leftPercent','timeoutMinutes')) {
        $value = $profile[$field]
        if ($value -isnot [int] -and $value -isnot [long]) { throw "$field must be an integer." }
    }
    if ($profile.leftPercent -lt 25 -or $profile.leftPercent -gt 75) { throw 'Left pane width must be 25-75 percent.' }
    if ($profile.timeoutMinutes -lt 1 -or $profile.timeoutMinutes -gt 60) { throw 'Timeout must be 1-60 minutes.' }
    if ($profile.xboxSide -notin @('left','right')) { throw 'Xbox side must be left or right.' }
    if ($profile.borderlessXbox -isnot [bool] -or $profile.autoDetectGame -isnot [bool]) { throw 'Options must be booleans.' }
    $profile
}
function Get-SetteeLayout {
    param([int]$Width,[int]$Height,[Parameter(Mandatory)]$Profile)
    if ($Width -le 0 -or $Height -le 0) { throw 'Display dimensions must be positive.' }
    $leftWidth = [int][Math]::Floor($Width * $Profile.leftPercent / 100)
    $left = [pscustomobject]@{ X=0; Y=0; Width=$leftWidth; Height=$Height }
    $right = [pscustomobject]@{ X=$leftWidth; Y=0; Width=($Width-$leftWidth); Height=$Height }
    if ($Profile.xboxSide -eq 'left') { [pscustomobject]@{ Xbox=$left; Gfn=$right } }
    else { [pscustomobject]@{ Xbox=$right; Gfn=$left } }
}
function Get-SetteeDataPath {
    Join-Path $env:LOCALAPPDATA 'Settee'
}
function Read-SetteeProfile {
    $path = Join-Path (Get-SetteeDataPath) 'profile.json'
    if (Test-Path -LiteralPath $path) {
        return ConvertTo-SetteeProfile (Get-Content -LiteralPath $path -Raw | ConvertFrom-Json)
    }
    $profile = Get-SetteeDefaults
    # Migrate the original prototype, without ever writing back to its configuration.
    $legacy = Join-Path $env:LOCALAPPDATA 'Xbox-GFN-SplitScreen\launcher.json'
    if (Test-Path -LiteralPath $legacy) {
        $old = Get-Content -LiteralPath $legacy -Raw | ConvertFrom-Json
        if ($old.PSObject.Properties['XboxConsoleId'] -and $old.XboxConsoleId -match '^[A-Fa-f0-9]{16}$') { $profile.xboxConsoleId = $old.XboxConsoleId }
    }
    return $profile
}
function Save-SetteeProfile {
    param([Parameter(Mandatory)]$Profile)
    $validated = ConvertTo-SetteeProfile $Profile
    $dir = Get-SetteeDataPath
    New-Item -ItemType Directory -Path $dir -Force | Out-Null
    $path = Join-Path $dir 'profile.json'
    $temp = Join-Path $dir ('profile-' + [guid]::NewGuid().ToString('N') + '.tmp')
    try {
        $validated | ConvertTo-Json | Set-Content -LiteralPath $temp -Encoding UTF8
        Move-Item -Path $temp -Destination $path -Force
    } finally { if (Test-Path -LiteralPath $temp) { Remove-Item -LiteralPath $temp } }
}
Export-ModuleMember -Function Get-SetteeDefaults,ConvertTo-SetteeProfile,Get-SetteeLayout,Get-SetteeDataPath,Read-SetteeProfile,Save-SetteeProfile
