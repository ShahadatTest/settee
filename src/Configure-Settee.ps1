# Open the bundled offline web configurator, then import the downloaded profile.
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Windows.Forms
Import-Module (Join-Path $PSScriptRoot 'Profile.psm1') -Force
try {
    $webDir = Join-Path $PSScriptRoot 'web'
    if (-not (Test-Path (Join-Path $webDir 'index.html'))) { $webDir = Join-Path (Split-Path -Parent $PSScriptRoot) 'docs' }
    $page = Join-Path $webDir 'index.html'
    Start-Process -FilePath $page
    Write-Host 'Use the browser to configure Settee and download settee.json.'
    Write-Host 'To edit a saved profile, first import it in the browser.'
    Write-Host ('Saved profile folder: ' + (Get-SetteeDataPath))
    [void](Read-Host 'Press Enter once you have downloaded the new profile')
    $picker = New-Object System.Windows.Forms.OpenFileDialog
    $picker.Title = 'Select your downloaded settee.json'
    $picker.Filter = 'Settee JSON profile (*.json)|*.json'
    $picker.InitialDirectory = Join-Path $env:USERPROFILE 'Downloads'
    if ($picker.ShowDialog() -eq [System.Windows.Forms.DialogResult]::OK) {
        $profile = ConvertTo-SetteeProfile (Get-Content -LiteralPath $picker.FileName -Raw | ConvertFrom-Json)
        Save-SetteeProfile $profile
        Write-Host 'Profile saved. Launch Settee to use it.' -ForegroundColor Green
    } else { Write-Host 'No changes saved.' }
    $picker.Dispose()
} catch {
    Write-Host $_.Exception.Message -ForegroundColor Red
    [void](Read-Host 'Press Enter to close')
    exit 1
}
