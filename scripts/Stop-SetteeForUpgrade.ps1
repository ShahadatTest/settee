param([Parameter(Mandatory)][string]$InstallDir)
$ErrorActionPreference='Stop'
$root=[IO.Path]::GetFullPath($InstallDir).TrimEnd('\')+'\'
function Get-InstalledSettee {
    Get-Process -Name 'Settee','Settee.WorkspaceHost','Settee.WindowMover' -ErrorAction SilentlyContinue | Where-Object {
        try { $_.Path -and $_.Path.StartsWith($root,[StringComparison]::OrdinalIgnoreCase) } catch { $false }
    }
}
try {
    # Stop only Settee processes from this installation, never the gaming clients.
    $processes=@(Get-InstalledSettee)
    foreach($p in $processes) {
        if($p.ProcessName -eq 'Settee.WindowMover') { Stop-Process -Id $p.Id -ErrorAction SilentlyContinue }
        else { [void]$p.CloseMainWindow() }
    }
    $until=(Get-Date).AddSeconds(10)
    do {
        if(-not @(Get-InstalledSettee).Count) { exit 0 }
        Start-Sleep -Milliseconds 250
    } until ((Get-Date) -ge $until)
    exit 1
} catch { exit 1 }
