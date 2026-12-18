# Freefall pour Windows : la barre Ctrl+Espace qui clique et tape

Tu appuies sur **Ctrl+Espace**, tu écris (ou dictes) ce que tu veux, et [Freefall](https://github.com/walidboulanouar/freefall) le fait sur ton écran : il regarde, bouge la vraie souris et tape au vrai clavier. C'est l'alternative open source à Skydive d'OpenAI, ici en version Windows avec une barre de lancement.

![La barre Ctrl+Espace](docs/barre.png)

## Ce que ce dépôt ajoute

Sur Windows, Freefall 0.3.0 est en preview et se pilote surtout depuis un terminal. Ce dépôt ajoute :

- **une barre Ctrl+Espace** disponible partout, qui lance le mode live de Freefall (`freefall.cli run --live`) sans fenêtre de terminal ;
- **un rouage de réglages** : fournisseur (OpenRouter, Anthropic ou OpenAI), clé API chiffrée par Windows (DPAPI, liée à ton compte), modèle ;
- **deux modes** : AUTO (il agit seul) ou MANUEL (avant un envoi, un paiement ou une suppression, il te demande : Entrée = oui, N = non) ;
- **un bandeau en bas de l'écran** qui dit ce qu'il fait, avec les tokens et un prix approximatif (catalogue public OpenRouter) ;
- **des consignes permanentes** ajoutées à chaque tâche (`consignes.txt`, modifiable) et des réglages Freefall plus précis (image en 1920 px, 5 minutes par tâche) ;
- **le démarrage avec Windows**.

## Installer

Ouvre **PowerShell** (touche Windows, tape `PowerShell`, Entrée) et colle :

```powershell
irm https://raw.githubusercontent.com/AlanECE/freefall-windows/main/install.ps1 | iex
```

Le script télécharge le MSI officiel de Freefall v0.3.0 depuis [ses releases](https://github.com/walidboulanouar/freefall/releases/tag/v0.3.0), **vérifie son empreinte SHA-256** avec le fichier `SHA256SUMS` publié à côté, l'installe (Windows te demande ton accord : le MSI n'est pas encore signé, donc « Éditeur inconnu »), puis copie la barre dans `%LOCALAPPDATA%\FreefallWindows`, crée le raccourci de démarrage et lance la barre.

Ce qu'il te faut : Windows 10 ou 11 en 64 bits, et une clé API d'un fournisseur de modèles. Le plus simple : [OpenRouter](https://openrouter.ai) (un compte, quelques dollars de crédit, une clé).

## Régler

1. **Ctrl+Espace** → clique sur le **rouage**.
2. Fournisseur **OpenRouter**, colle ta **clé API**, choisis le **modèle** → **Enregistrer**.

![Les réglages](docs/reglages.png)

Modèles conseillés (OpenRouter) :

| Modèle | Nom à coller | Pour quoi |
|---|---|---|
| DeepSeek V4.1 Flash 1214 | `deepseek/deepseek-v4.1-flash-1214` | le défaut : rapide et très peu cher |
| Claude Sonnet 5.5 | `anthropic/claude-sonnet-5.5` | le plus fiable sur les longues tâches |
| Gemma 4 31B (gratuit) | `google/gemma-4-31b-it:free` | gratuit, voit l'écran |
| Nemotron 3.5 Super VL (gratuit) | `nvidia/nemotron-3.5-super-vl:free` | gratuit, voit l'écran |

Le modèle doit **voir les images** (l'écran lui est envoyé en capture). Sur [openrouter.ai/models](https://openrouter.ai/models), le bouton à côté du nom d'un modèle copie son nom exact.

![Copier le nom du modèle sur OpenRouter](docs/openrouter-modele.png)

## Utiliser

- **Ctrl+Espace**, écris ta tâche, **Entrée**. Lâche la souris : il travaille.
- **Tab** dans la barre = AUTO / MANUEL.
- **Ctrl+Espace** pendant une tâche, ou **Échap deux fois** = tout s'arrête.
- Tu peux dicter au lieu de taper avec n'importe quel outil de dictée (Wispr Flow, FreeFlow…).

Exemple :

> Va sur github.com/trending et lis les 10 dépôts du jour. Crée un nouveau Google Doc appelé « Idées » et écris les 5 plus intéressants, un par ligne. Arrête-toi quand c'est écrit.

## Sécurité : à lire

- **Une capture de ton écran part chez le fournisseur du modèle** à chaque étape (OpenRouter et le modèle choisi). Ferme ce qui ne doit pas être vu.
- Il clique et tape **pour de vrai** sur ton écran principal. Ne touche pas la souris pendant une tâche (ça le met en pause).
- Pour tout ce qui est sensible (banque, e-mails importants, paiements, comptes pro) : **mode MANUEL**, et reste devant l'écran.
- Donne une **limite de crédit** à ta clé API sur OpenRouter.
- Les modèles se trompent : relis ce qu'il a fait.

## Fichiers

| Où | Quoi |
|---|---|
| `%LOCALAPPDATA%\FreefallWindows\` | la barre, `modele.txt`, `mode.txt`, `consignes.txt`, `tokens.txt`, `runs\` (journal des tâches) |
| `%APPDATA%\FreefallBarre\` | les clés API, chiffrées pour ton compte Windows |
| `%USERPROFILE%\.config\freefall\config.toml` | réglages Freefall (écrit seulement s'il n'existe pas) |

## Dépannage

- **Rien ne se passe avec Ctrl+Espace** : un autre logiciel prend déjà ce raccourci (changement de langue, lanceur…). Libère-le, puis relance « Freefall Ctrl+Espace » depuis le menu Démarrer.
- **Il clique à côté** : avec deux écrans, il travaille sur l'écran **principal** seulement. Mets la fenêtre dessus.
- **Il ouvre un Chrome sans tes comptes** : ouvre ton Chrome habituel avant de lancer la tâche.
- **« clé API manquante »** : rouage → colle la clé → Enregistrer.
- **Une fenêtre lancée en administrateur ne réagit pas** : Windows bloque les clics d'un programme normal vers une fenêtre administrateur.

## Désinstaller

```powershell
irm https://raw.githubusercontent.com/AlanECE/freefall-windows/main/uninstall.ps1 | iex
```

Retire la barre, ses raccourcis, ses réglages, les clés chiffrées, le `config.toml` qu'elle a écrit, puis Freefall lui-même. Pour garder Freefall : `$env:FREEFALL_GARDER_MSI = '1'` avant la commande.

## Crédits et licence

- [Freefall](https://github.com/walidboulanouar/freefall) de Walid Boulanouar, licence MIT : tout le travail de l'agent (vision, décisions, souris, clavier) est le sien. Ce dépôt n'en est qu'une surcouche Windows non officielle, sans lien avec son auteur ni avec OpenAI.
- Ce dépôt : licence MIT, voir [LICENSE](LICENSE).

---

## English

**Freefall for Windows: a Ctrl+Space bar that clicks and types.** Press Ctrl+Space anywhere, type (or dictate) a task, and [Freefall](https://github.com/walidboulanouar/freefall) does it on your screen with the real mouse and keyboard, using its live mode (`freefall.cli run --live`) from the official MSI.

**Install** (PowerShell, no admin needed, Windows asks for consent for the MSI):

```powershell
irm https://raw.githubusercontent.com/AlanECE/freefall-windows/main/install.ps1 | iex
```

It downloads the official Freefall v0.3.0 MSI, checks its SHA-256 against the published `SHA256SUMS`, installs it, copies the bar to `%LOCALAPPDATA%\FreefallWindows`, adds a startup shortcut and starts the bar.

**Set up**: Ctrl+Space → gear icon → provider (OpenRouter, Anthropic or OpenAI), API key (encrypted with Windows DPAPI), model → Save. Default model: `deepseek/deepseek-v4.1-flash-1214` on OpenRouter; most reliable: `anthropic/claude-sonnet-5.5`; free models that can see images: `google/gemma-4-31b-it:free`, `nvidia/nemotron-3.5-super-vl:free`.

**Use**: Enter runs the task, Tab switches AUTO / MANUAL (MANUAL asks before sending, paying or deleting: Enter = yes, N = no), Ctrl+Space during a task or Esc twice stops everything.

**Security**: a screenshot of your screen goes to the model provider at every step. It really clicks and types on your primary display. Use MANUAL mode for sensitive accounts, set a credit limit on your API key, and check what it did.

**Uninstall**: `irm https://raw.githubusercontent.com/AlanECE/freefall-windows/main/uninstall.ps1 | iex`

Unofficial Windows add-on, not affiliated with Freefall's author or OpenAI. Freefall by Walid Boulanouar, MIT. This repo: MIT.
