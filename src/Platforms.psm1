Set-StrictMode -Version Latest
# Only reviewed, bundled code is loaded. Profiles cannot refer to arbitrary plugin paths.
$registry = @{
    greenlight = 'Greenlight.psm1'
    geforcenow = 'GeForceNow.psm1'
}
function Get-SetteePlatform {
    param([Parameter(Mandatory)][string]$Id,[ValidateSet('video','game')][string]$Role)
    if (-not $registry.ContainsKey($Id)) { throw "Unknown platform adapter: $Id" }
    $path = Join-Path (Join-Path $PSScriptRoot 'platforms') $registry[$Id]
    $module = Import-Module -Name $path -Force -PassThru -Scope Local
    $adapter = & $module { Get-PlatformAdapter }
    if ($adapter.Id -ne $Id -or $adapter.Role -ne $Role) { throw "Platform $Id does not support role $Role." }
    foreach ($field in @('CandidatePaths','LaunchArguments','MatchesProcess')) {
        if ($adapter[$field] -isnot [scriptblock]) { throw "Platform $Id lacks $field." }
    }
    if ($Role -eq 'game' -and ($adapter.TestGameWindow -isnot [scriptblock] -or $adapter.IsHomeWindow -isnot [scriptblock])) { throw "Platform $Id lacks game detection." }
    $adapter
}
Export-ModuleMember -Function Get-SetteePlatform
