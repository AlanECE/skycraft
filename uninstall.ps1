# freefall-windows - desinstalle tout ce que install.ps1 a pose.
#   irm https://raw.githubusercontent.com/AlanECE/freefall-windows/main/uninstall.ps1 | iex
# Pour garder Freefall (le programme officiel) et ne retirer que la barre :
#   $env:FREEFALL_GARDER_MSI = '1'; irm https://raw.githubusercontent.com/AlanECE/freefall-windows/main/uninstall.ps1 | iex

function Uninstall-FreefallWindows {
    $ErrorActionPreference = 'Stop'
    $Dir     = Join-Path $env:LOCALAPPDATA 'FreefallWindows'
    $Keys    = Join-Path $env:APPDATA 'FreefallBarre'
    $Cfg     = Join-Path $env:USERPROFILE '.config\freefall\config.toml'
    function Step($t) { Write-Host ''; Write-Host "> $t" -ForegroundColor Cyan }

    Step 'Arret de la barre'
    Get-CimInstance Win32_Process -Filter "Name='powershell.exe'" -ErrorAction SilentlyContinue |
        Where-Object { $_.CommandLine -like '*barre-freefall.ps1*' } |
        ForEach-Object { Stop-Process -Id $_.ProcessId -Force -ErrorAction SilentlyContinue }

    Step 'Raccourcis'
    foreach ($lnk in @((Join-Path ([Environment]::GetFolderPath('Startup')) 'Freefall Ctrl+Espace.lnk'),
                       (Join-Path ([Environment]::GetFolderPath('Programs')) 'Freefall Ctrl+Espace.lnk'))) {
        if (Test-Path $lnk) {
            $t = (New-Object -ComObject WScript.Shell).CreateShortcut($lnk).Arguments
            if ($t -like '*FreefallWindows*barre-freefall.ps1*') { Remove-Item $lnk -Force; Write-Host "  supprime : $lnk" }
        }
    }

    Step 'Reglages de la barre, historique des taches et cles API chiffrees'
    foreach ($d in @($Dir, $Keys)) { if (Test-Path $d) { Remove-Item $d -Recurse -Force; Write-Host "  supprime : $d" } }

    if ((Test-Path $Cfg) -and ((Get-Content $Cfg -TotalCount 1) -like '*freefall-windows*')) {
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
}

Uninstall-FreefallWindows
