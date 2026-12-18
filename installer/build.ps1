# Construit dist\SkyCraft-Setup.exe (aucun outil a installer : csc.exe du .NET Framework 4 fourni avec Windows).
$ErrorActionPreference = 'Stop'
$racine = Split-Path -Parent $PSScriptRoot
$csc = Join-Path $env:WINDIR 'Microsoft.NET\Framework64\v4.0.30319\csc.exe'
New-Item -ItemType Directory -Force (Join-Path $racine 'dist') | Out-Null
$res = @(
  'skycraft.ps1', 'uninstall.ps1', 'consignes.txt', 'config.toml', 'LICENSE',
  'assets\skycraft-64.png', 'assets\skycraft-256.png', 'assets\skycraft.ico',
  'assets\fonts\Figtree-Regular.ttf', 'assets\fonts\Figtree-Medium.ttf', 'assets\fonts\Figtree-SemiBold.ttf', 'assets\fonts\Figtree-Bold.ttf', 'assets\fonts\OFL.txt'
) | ForEach-Object { '/resource:"' + (Join-Path $racine $_) + '",' + (Split-Path -Leaf $_) }
$out = Join-Path $racine 'dist\SkyCraft-Setup.exe'
& $csc /nologo /target:winexe /optimize+ /codepage:65001 "/out:$out" "/win32icon:$(Join-Path $racine 'assets\skycraft.ico')" `
    /r:System.dll /r:System.Drawing.dll /r:System.Windows.Forms.dll /r:System.Management.dll $res (Join-Path $PSScriptRoot 'SkyCraftSetup.cs')
if ($LASTEXITCODE -ne 0) { throw "csc a echoue ($LASTEXITCODE)" }
$h = (Get-FileHash -Algorithm SHA256 $out).Hash.ToLower()
"$h  SkyCraft-Setup.exe" | Set-Content -Encoding ascii (Join-Path $racine 'dist\SHA256SUMS.txt')
Write-Host "OK : $out ($([math]::Round((Get-Item $out).Length/1MB,2)) Mo) sha256 $h"
