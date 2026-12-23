param([string]$OutputDir)
$ErrorActionPreference='Stop'
$root=Split-Path -Parent $PSScriptRoot
if (-not $OutputDir) { $OutputDir=Join-Path $root 'build\native' }
New-Item -ItemType Directory -Force -Path $OutputDir | Out-Null
$csc=Join-Path $env:WINDIR 'Microsoft.NET\Framework64\v4.0.30319\csc.exe'
if (-not (Test-Path $csc)) { $csc=Join-Path $env:WINDIR 'Microsoft.NET\Framework\v4.0.30319\csc.exe' }
if (-not (Test-Path $csc)) { throw '.NET Framework C# compiler not found.' }
& $csc /nologo /target:winexe /optimize+ /platform:anycpu "/out:$OutputDir\Settee.WindowMover.exe" (Join-Path $root 'native\WindowMover.cs')
if ($LASTEXITCODE -ne 0) { throw 'Native window mover compilation failed.' }

& $csc /nologo /target:winexe /optimize+ /platform:anycpu /reference:System.Windows.Forms.dll /reference:System.Drawing.dll /reference:System.Web.Extensions.dll "/out:$OutputDir\Settee.WorkspaceHost.exe" (Join-Path $root 'native\WorkspaceHost.cs')
if ($LASTEXITCODE -ne 0) { throw 'Workspace host compilation failed.' }
