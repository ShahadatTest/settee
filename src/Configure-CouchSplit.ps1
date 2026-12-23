# Open the bundled offline web configurator, then import the downloaded profile.
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Windows.Forms
Import-Module (Join-Path $PSScriptRoot 'Profile.psm1') -Force
try {
    $webDir = Join-Path $PSScriptRoot 'web'
    if (-not (Test-Path (Join-Path $webDir 'index.html'))) { $webDir = Join-Path (Split-Path -Parent $PSScriptRoot) 'docs' }
    $page = Join-Path $webDir 'index.html'
    Start-Process -FilePath $page
    Write-Host 'Use the browser to configure CouchSplit and download couchsplit.json.'
    Write-Host 'To edit a saved profile, first import it in the browser.'
    Write-Host ('Saved profile folder: ' + (Get-CouchSplitDataPath))
    [void](Read-Host 'Press Enter once you have downloaded the new profile')
    $picker = New-Object System.Windows.Forms.OpenFileDialog
    $picker.Title = 'Select your downloaded couchsplit.json'
    $picker.Filter = 'CouchSplit JSON profile (*.json)|*.json'
    $picker.InitialDirectory = Join-Path $env:USERPROFILE 'Downloads'
    if ($picker.ShowDialog() -eq [System.Windows.Forms.DialogResult]::OK) {
        $profile = ConvertTo-CouchSplitProfile (Get-Content -LiteralPath $picker.FileName -Raw | ConvertFrom-Json)
        Save-CouchSplitProfile $profile
        Write-Host 'Profile saved. Launch CouchSplit to use it.' -ForegroundColor Green
    } else { Write-Host 'No changes saved.' }
    $picker.Dispose()
} catch {
    Write-Host $_.Exception.Message -ForegroundColor Red
    [void](Read-Host 'Press Enter to close')
    exit 1
}
