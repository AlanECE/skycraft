# SkyCraft - desinstalle tout ce que install.ps1 ou SkyCraft-Setup.exe a pose.
#   irm https://raw.githubusercontent.com/AlanECE/skycraft/main/uninstall.ps1 | iex
# Pour garder le moteur Freefall (le programme officiel) et ne retirer que SkyCraft :
#   $env:FREEFALL_GARDER_MSI = '1'; irm https://raw.githubusercontent.com/AlanECE/skycraft/main/uninstall.ps1 | iex

function Uninstall-SkyCraft {
    $ErrorActionPreference = 'Stop'
    $Dir     = Join-Path $env:LOCALAPPDATA 'SkyCraft'
    $Keys    = Join-Path $env:APPDATA 'SkyCraft'
    $Cfg     = Join-Path $env:USERPROFILE '.config\freefall\config.toml'
    function Step($t) { Write-Host ''; Write-Host "> $t" -ForegroundColor Cyan }

    Step 'Arret de SkyCraft'
    Get-CimInstance Win32_Process -Filter "Name='powershell.exe'" -ErrorAction SilentlyContinue |
        Where-Object { $_.CommandLine -like '*skycraft.ps1*' -or $_.CommandLine -like '*barre-freefall.ps1*' } |
        ForEach-Object { Stop-Process -Id $_.ProcessId -Force -ErrorAction SilentlyContinue }

    Step 'Raccourcis'
    foreach ($lnk in @((Join-Path ([Environment]::GetFolderPath('Startup')) 'SkyCraft.lnk'),
                       (Join-Path ([Environment]::GetFolderPath('Programs')) 'SkyCraft.lnk'),
                       (Join-Path ([Environment]::GetFolderPath('Desktop')) 'SkyCraft.lnk'))) {
        if (Test-Path $lnk) {
            $t = (New-Object -ComObject WScript.Shell).CreateShortcut($lnk).Arguments
            if ($t -like '*SkyCraft*skycraft.ps1*') { Remove-Item $lnk -Force; Write-Host "  supprime : $lnk" }
        }
    }

    # Entree « Applications installees » posee par SkyCraft-Setup.exe
    Remove-Item 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Uninstall\SkyCraft' -Recurse -Force -ErrorAction SilentlyContinue

    Step 'Reglages, historique des conversations et cles API chiffrees'
    foreach ($d in @($Dir, $Keys)) { if (Test-Path $d) { Remove-Item $d -Recurse -Force; Write-Host "  supprime : $d" } }

    if ((Test-Path $Cfg) -and ((Get-Content $Cfg -TotalCount 1) -like '*SkyCraft*')) {
        Remove-Item $Cfg -Force; Write-Host "  supprime : $Cfg"
    } elseif (Test-Path $Cfg) {
        Write-Host "  $Cfg n'a pas ete ecrit par install.ps1 : garde tel quel"
    }

    if ($env:FREEFALL_GARDER_MSI -eq '1') {
        Step 'Freefall (programme officiel) garde, comme demande'
    } else {
        $app = Get-ItemProperty 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall\*',
                               'HKLM:\SOFTWARE\WOW6432Node\Microsoft\Windows\CurrentVersion\Uninstall\*',
                               'HKCU:\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall\*' -ErrorAction SilentlyContinue |
               Where-Object { $_.DisplayName -eq 'Freefall' -and $_.PSChildName -match '^\{[0-9A-Fa-f-]+\}$' } | Select-Object -First 1
        if ($app) {
            Step "Desinstallation de Freefall $($app.DisplayVersion) (accepte la demande de Windows)"
            $p = Start-Process msiexec.exe -ArgumentList @('/x', $app.PSChildName, '/qb', '/norestart') -Verb RunAs -Wait -PassThru
            if (@(0, 3010, 1605) -notcontains $p.ExitCode) { Write-Host "  msiexec a renvoye le code $($p.ExitCode)" -ForegroundColor Yellow }
        } else {
            Step 'Freefall (programme officiel) deja absent'
        }
    }
    Write-Host ''
    Write-Host 'Termine. Pense a supprimer ta cle API sur le site du fournisseur si tu ne t en sers plus.' -ForegroundColor Green
    Write-Host 'Modeles locaux : ils restent sur ton disque tant que tu ne desinstalles pas Ollama (Parametres Windows > Applications).' -ForegroundColor Gray
}

Uninstall-SkyCraft
