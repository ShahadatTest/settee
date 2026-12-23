$ErrorActionPreference='Stop'
$root=Split-Path -Parent $PSScriptRoot
Import-Module (Join-Path $root 'src\Launch.psm1') -Force
function Assert($condition,$message) { if (-not $condition) { throw $message } }
$entries=@(
    [pscustomobject]@{Role='video';Source=@{name='Offline Xbox'}},
    [pscustomobject]@{Role='game';Source=@{name='PC'}}
)
$events=New-Object 'System.Collections.Generic.List[string]'
$result=@(Invoke-SetteeSourceLaunch -Entries $entries -Start {
    param($e)
    $events.Add('start '+$e.Source.name)
    if ($e.Role -eq 'video') { throw 'Offline test' }
} -Place {
    param($e)
    $events.Add('place '+$e.Source.name)
} -Refresh {
    param($e)
    $events.Add('refresh '+$e.Source.name)
} -Report {
    param($e,$stage,$message)
    $events.Add('failed '+$stage+' '+$e.Source.name)
})
Assert ($result.Count -eq 2 -and -not $result[0].Placed -and $result[1].Placed) 'Offline source prevented the other source from positioning.'
Assert (($events -join '|') -eq 'start Offline Xbox|failed start Offline Xbox|start PC|place PC') 'Incorrect start isolation.'
$events.Clear()
$result=@(Invoke-SetteeSourceLaunch -Entries $entries -Start {
    param($e)
    $events.Add('start '+$e.Source.name)
} -Place {
    param($e)
    $events.Add('place '+$e.Source.name)
    if ($e.Role -eq 'video') { throw 'Client window missing' }
} -Refresh {
    param($e)
    $events.Add('refresh '+$e.Source.name)
} -Report {
    param($e,$stage,$message)
    $events.Add('failed '+$stage+' '+$e.Source.name)
})
Assert ($result[1].Placed -and -not $result[0].Placed) 'Video window failure prevented game placement.'
Assert (($events -join '|') -eq 'start Offline Xbox|start PC|place Offline Xbox|failed position Offline Xbox|place PC') 'Clients were not started before waiting.'
$result=@(Invoke-SetteeSourceLaunch -Entries $entries -Start {param($e)} -Place {param($e)} -Refresh {param($e) throw 'Closed'} -Report {param($e,$stage,$message)})
Assert ($result[1].Placed -and -not $result[0].Placed) 'Late video close prevented partial success.'
Write-Host 'Source startup, placement and refresh failure isolation passed.'

$events.Clear()
$result=@(Invoke-SetteeSourceLaunch -Entries $entries -Start {param($e) $events.Add('start '+$e.Role)} -Prepare {param($e) if($e.Role -eq 'game'){$events.Add('arm game')}} -Place {param($e) $events.Add('place '+$e.Role);if($e.Role -eq 'video'){throw 'Offline'}} -Refresh {param($e)} -Report {param($e,$stage,$message)})
Assert (($events -join '|') -eq 'start video|start game|arm game|place video|place game') 'Game mover was not armed before video placement.'
