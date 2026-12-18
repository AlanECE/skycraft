# SkyCraft 1.1 - installe le moteur Freefall (MSI officiel v0.3.0) + la barre SkyCraft (Ctrl+Espace) qui clique et tape.
# Plus simple : telecharge SkyCraft-Setup.exe sur https://github.com/AlanECE/skycraft/releases/latest
# Colle cette ligne dans PowerShell (pas besoin d'etre administrateur, Windows te demandera l'accord pour le MSI) :
#   irm https://raw.githubusercontent.com/AlanECE/skycraft/main/install.ps1 | iex
# Ou, depuis un clone du depot :  powershell -ExecutionPolicy Bypass -File .\install.ps1

function Install-SkyCraft {
    $ErrorActionPreference = 'Stop'
    $ProgressPreference = 'SilentlyContinue'
    [Net.ServicePointManager]::SecurityProtocol = [Net.ServicePointManager]::SecurityProtocol -bor [Net.SecurityProtocolType]::Tls12

    $Version  = 'v0.3.0'
    $MsiName  = 'Freefall-windows-x64.msi'
    $Release  = "https://github.com/walidboulanouar/freefall/releases/download/$Version"
    $RawBase  = 'https://raw.githubusercontent.com/AlanECE/skycraft/main'
    $Dir      = Join-Path $env:LOCALAPPDATA 'SkyCraft'
    $CfgDir   = Join-Path $env:USERPROFILE '.config\freefall'
    $Barre    = Join-Path $Dir 'skycraft.ps1'
    $Startup  = [Environment]::GetFolderPath('Startup')
    $Programs = [Environment]::GetFolderPath('Programs')
    $Local    = $null
    if ($PSScriptRoot -and (Test-Path (Join-Path $PSScriptRoot 'skycraft.ps1'))) { $Local = $PSScriptRoot }

    function Step($t) { Write-Host ''; Write-Host "> $t" -ForegroundColor Magenta }
    function Find-Python {
        foreach ($b in @($env:ProgramFiles, ${env:ProgramFiles(x86)}, (Join-Path $env:LOCALAPPDATA 'Programs'))) {
            if ($b) { $p = Join-Path $b 'Freefall\brain\python\python.exe'; if (Test-Path $p) { return $p } }
        }
        return $null
    }
    function Get-RepoFile($name, $dest) {
        if ($Local) { Copy-Item (Join-Path $Local $name) $dest -Force }
        else { Invoke-WebRequest -UseBasicParsing -Uri "$RawBase/$name" -OutFile $dest }
    }

    Write-Host ''
    Write-Host '  SkyCraft  -  l alternative gratuite et open source a OpenAI Skydive, sur Windows' -ForegroundColor Magenta
    if (-not [Environment]::Is64BitOperatingSystem) { throw 'SkyCraft demande un Windows 64 bits.' }

    # 1. Le moteur : Freefall officiel (MSI de la release GitHub, empreinte SHA-256 verifiee)
    $py = Find-Python
    if ($py) {
        Step "Moteur Freefall deja installe ($py)"
    } else {
        Step "Telechargement du moteur Freefall $Version (MSI officiel, ~31 Mo)"
        $tmp = Join-Path $env:TEMP 'skycraft-install'
        New-Item -ItemType Directory -Force $tmp | Out-Null
        $msi = Join-Path $tmp $MsiName
        Invoke-WebRequest -UseBasicParsing -Uri "$Release/$MsiName" -OutFile $msi
        $sums = (Invoke-WebRequest -UseBasicParsing -Uri "$Release/SHA256SUMS").Content
        if ($sums -is [byte[]]) { $sums = [Text.Encoding]::UTF8.GetString($sums) }
        $line = ($sums -split "`n") | Where-Object { $_ -match [regex]::Escape($MsiName) } | Select-Object -First 1
        if (-not $line) { throw "SHA256SUMS ne contient pas $MsiName" }
        $expected = ($line.Trim() -split '\s+')[0].ToLower()
        $actual = (Get-FileHash -Algorithm SHA256 $msi).Hash.ToLower()
        if ($expected -ne $actual) { Remove-Item $msi -Force; throw "Empreinte SHA-256 differente : MSI supprime, installation arretee. Attendu $expected, recu $actual" }
        Write-Host "  Empreinte SHA-256 verifiee : $actual" -ForegroundColor Green
        Step 'Installation du moteur (accepte la demande de Windows)'
        $p = Start-Process msiexec.exe -ArgumentList @('/i', "`"$msi`"", '/qb', '/norestart') -Verb RunAs -Wait -PassThru
        if ($p.ExitCode -eq 1602) { throw 'Installation annulee.' }
        if (@(0, 3010) -notcontains $p.ExitCode) { throw "L'installeur Freefall a renvoye le code $($p.ExitCode)." }
        $py = Find-Python
        if (-not $py) { throw "Freefall installe, mais son cerveau Python est introuvable (Freefall\brain\python\python.exe)." }
        Write-Host "  OK : $py" -ForegroundColor Green
    }

    # 2. La barre SkyCraft (on arrete d'abord toute ancienne barre, sinon Ctrl+Espace serait deja pris)
    Step "Installation de SkyCraft dans $Dir"
    Get-CimInstance Win32_Process -Filter "Name='powershell.exe'" -ErrorAction SilentlyContinue |
        Where-Object { $_.CommandLine -like '*skycraft.ps1*' -or $_.CommandLine -like '*barre-freefall.ps1*' -or $_.CommandLine -like '*raccourci-freefall.ps1*' } |
        ForEach-Object { Stop-Process -Id $_.ProcessId -Force -ErrorAction SilentlyContinue }
    $sh = New-Object -ComObject WScript.Shell
    foreach ($old in @((Join-Path $Startup 'Freefall Ctrl+Espace.lnk'), (Join-Path $Programs 'Freefall Ctrl+Espace.lnk'))) {
        if (Test-Path $old) {
            $a = $sh.CreateShortcut($old).Arguments
            if ($a -like '*barre-freefall.ps1*' -or $a -like '*raccourci-freefall.ps1*') { Remove-Item $old -Force; Write-Host "  ancienne barre retiree : $old" }
        }
    }
    New-Item -ItemType Directory -Force (Join-Path $Dir 'runs') | Out-Null
    Get-RepoFile 'skycraft.ps1' $Barre
    Get-RepoFile 'assets/skycraft-64.png' (Join-Path $Dir 'skycraft-64.png')
    Get-RepoFile 'assets/skycraft.ico' (Join-Path $Dir 'skycraft.ico')
    Get-RepoFile 'uninstall.ps1' (Join-Path $Dir 'uninstall.ps1')
    New-Item -ItemType Directory -Force (Join-Path $Dir 'fonts') | Out-Null
    foreach ($f in @('Figtree-Regular.ttf', 'Figtree-Medium.ttf', 'Figtree-SemiBold.ttf', 'Figtree-Bold.ttf', 'OFL.txt')) {
        Get-RepoFile "assets/fonts/$f" (Join-Path $Dir "fonts\$f")
    }
    $cons = Join-Path $Dir 'consignes.txt'
    if (Test-Path $cons) { Write-Host '  consignes.txt deja la : garde tel quel' }
    else { Get-RepoFile 'consignes.txt' $cons }

    # 3. Reglages du moteur (seulement s'il n'y en a pas deja)
    $cfg = Join-Path $CfgDir 'config.toml'
    if (Test-Path $cfg) { Step "config.toml existe deja : garde tel quel" }
    else {
        Step "Reglages du moteur ($cfg)"
        New-Item -ItemType Directory -Force $CfgDir | Out-Null
        Get-RepoFile 'config.toml' $cfg
    }

    # 4. Raccourcis : demarrage avec Windows + menu Demarrer
    Step 'Raccourcis (demarrage avec Windows + menu Demarrer)'
    $ps = Join-Path $env:SystemRoot 'System32\WindowsPowerShell\v1.0\powershell.exe'
    $barreArgs = "-NoProfile -STA -ExecutionPolicy Bypass -WindowStyle Hidden -File `"$Barre`""
    foreach ($lnk in @((Join-Path $Startup 'SkyCraft.lnk'), (Join-Path $Programs 'SkyCraft.lnk'))) {
        $s = $sh.CreateShortcut($lnk)
        $s.TargetPath = $ps; $s.Arguments = $barreArgs; $s.WorkingDirectory = $Dir; $s.WindowStyle = 7
        $s.IconLocation = (Join-Path $Dir 'skycraft.ico'); $s.Description = 'SkyCraft (Ctrl+Espace)'
        $s.Save()
    }

    # 5. Lancement
    Step 'Lancement de SkyCraft'
    $env:SKYCRAFT_MONTRER = '1'
    Start-Process $ps -ArgumentList $barreArgs -WindowStyle Hidden
    Remove-Item Env:\SKYCRAFT_MONTRER -ErrorAction SilentlyContinue

    Write-Host ''
    Write-Host 'SkyCraft est pret.' -ForegroundColor Green
    Write-Host '  Ctrl+Espace   = ouvrir la barre (n importe ou)'
    Write-Host '  Rouage        = modele local 100 % gratuit (sur ta machine), cle API (OpenRouter, Anthropic, OpenAI) ou compte Ollama'
    Write-Host '  ?             = mode d emploi + modeles installes (bouton Supprimer)'
    Write-Host '  Tab           = mode AUTO / MANUEL      Entree = lancer'
    Write-Host '  Memoire       = la tache suivante reprend la conversation ; + Nouvelle / Historique'
    Write-Host '  Poignee       = en bas au centre, pour deplacer la barre'
    Write-Host '  Ctrl+Espace pendant une tache, ou Echap deux fois = tout arreter'
    Write-Host ''
    Write-Host 'Attention : l image de ton ecran part chez le fournisseur du modele. Mode MANUEL pour les comptes sensibles.' -ForegroundColor Yellow
}

Install-SkyCraft
