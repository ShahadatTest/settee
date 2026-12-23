# Source failures must not prevent unrelated source clients from starting.
function Invoke-SetteeSourceLaunch {
    param(
        [Parameter(Mandatory)]$Entries,
        [Parameter(Mandatory)][scriptblock]$Start,
        [Parameter(Mandatory)][scriptblock]$Place,
        [scriptblock]$Prepare={param($entry)},
        [Parameter(Mandatory)][scriptblock]$Refresh,
        [Parameter(Mandatory)][scriptblock]$Report
    )
    $states=@()
    # Launch all clients before waiting for any device to become ready.
    foreach ($entry in $Entries) {
        $state=[pscustomobject]@{Entry=$entry;Started=$false;Placed=$false;Error=''}
        $states+=$state
        try {
            & $Start $entry | Out-Null
            $state.Started=$true
            & $Prepare $entry | Out-Null
        } catch {
            $state.Started=$false
            $state.Error=$_.Exception.Message
            & $Report $entry 'start' $state.Error | Out-Null
        }
    }
    # Position video clients first, then interactive game windows, without changing layout.
    foreach ($role in 'video','game') {
        foreach ($state in @($states | Where-Object {$_.Started -and $_.Entry.Role -eq $role})) {
            try {
                & $Place $state.Entry | Out-Null
                $state.Placed=$true
            } catch {
                $state.Error=$_.Exception.Message
                & $Report $state.Entry 'position' $state.Error | Out-Null
            }
        }
    }
    # A late client failure must not undo the other panes or re-launch anything.
    foreach ($state in @($states | Where-Object {$_.Placed -and $_.Entry.Role -eq 'video'})) {
        try { & $Refresh $state.Entry | Out-Null }
        catch {
            $state.Error=$_.Exception.Message
            $state.Placed=$false
            & $Report $state.Entry 'refresh' $state.Error | Out-Null
        }
    }
    $states
}
Export-ModuleMember -Function Invoke-SetteeSourceLaunch
