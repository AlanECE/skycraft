<p align="center">
  <img src="assets/skycraft-256.png" width="128" height="128" alt="Icône de SkyCraft : un faucon gravé en piqué sur une tuile violette">
</p>

<h1 align="center">SkyCraft</h1>

<p align="center">
  <b>L'alternative gratuite et open source à Skydive d'OpenAI : une IA qui voit ton écran, clique et tape à ta place. Sur Windows.</b><br>
  Tu appuies sur <b>Ctrl+Espace</b>, tu écris (ou dictes) ce que tu veux, et l'agent le fait sur ton PC avec la vraie souris et le vrai clavier.
</p>

<p align="center">
  <a href="#installer">Installer</a> · <a href="#régler">Régler</a> · <a href="#utiliser">Utiliser</a> · <a href="#la-mémoire-des-conversations">Mémoire</a> · <a href="#sécurité--à-lire">Sécurité</a> · <a href="#english">English</a>
</p>

![La barre SkyCraft](docs/barre.png)

## Pourquoi SkyCraft

| | OpenAI Skydive | SkyCraft |
|---|---|---|
| Prix | ChatGPT Pro, 100 $ par mois minimum | **gratuit** (tu ne paies que le modèle, ou rien avec un modèle gratuit) |
| Système | Mac uniquement | **Windows** |
| Modèles | OpenAI seulement | **n'importe lequel** : DeepSeek, Claude, GPT, Gemma… |
| Code | fermé | **open source (MIT)** |
| Mémoire | — | **chaque conversation garde ce qui a été fait**, historique |

SkyCraft s'appuie sur le moteur open source [Freefall](https://github.com/walidboulanouar/freefall) (MIT). Sur Windows, Freefall 0.3.0 ne clique pas et ne tape pas (mode aperçu) : SkyCraft branche son mode live (`freefall.cli run --live`) derrière une vraie barre de lancement.

## Ce qu'il y a dedans

- **Ctrl+Espace partout** : la barre s'ouvre, tu écris ta tâche, Entrée. Pas de terminal.
- **La mémoire des conversations** : la tâche suivante sait ce que l'agent vient de faire et reprend là où il s'est arrêté. « + Nouvelle » repart de zéro, « Historique » rouvre une ancienne conversation.
- **Glisser-déposer** : la poignée en bas au centre déplace la barre (le bandeau aussi). La position est retenue.
- **Un rouage de réglages** : fournisseur (OpenRouter, Anthropic ou OpenAI), clé API chiffrée par Windows (DPAPI, liée à ton compte), modèle.
- **Deux modes** : AUTO (il agit seul) ou MANUEL (avant un envoi, un paiement ou une suppression, il te demande : Entrée = oui, N = non).
- **Un bandeau en bas de l'écran** qui dit ce qu'il fait, avec les tokens et un prix approximatif.
- **Des consignes permanentes** ajoutées à chaque tâche (`consignes.txt`, modifiable) et des réglages plus précis (capture en 1920 px, 5 minutes par tâche).
- **Le démarrage avec Windows**.

## Installer

Ouvre **PowerShell** (touche Windows, tape `PowerShell`, Entrée) et colle cette ligne :

```powershell
irm https://raw.githubusercontent.com/AlanECE/skycraft/main/install.ps1 | iex
```

C'est tout. Le script :

1. télécharge le moteur Freefall v0.3.0 depuis [ses releases officielles](https://github.com/walidboulanouar/freefall/releases/tag/v0.3.0), **vérifie son empreinte SHA-256** et l'installe (Windows te demande ton accord : le MSI n'est pas encore signé, donc « Éditeur inconnu ») ; s'il est déjà installé, il passe ;
2. installe SkyCraft dans `%LOCALAPPDATA%\SkyCraft` ;
3. crée les raccourcis (démarrage avec Windows + menu Démarrer) et ouvre la barre.

Ce qu'il te faut : Windows 10 ou 11 en 64 bits, et une clé API. Le plus simple : [OpenRouter](https://openrouter.ai) (un compte, quelques dollars de crédit ou un modèle gratuit, une clé).

## Régler

1. **Ctrl+Espace** → clique sur le **rouage**.
2. Fournisseur **OpenRouter**, colle ta **clé API**, choisis le **modèle** → **Enregistrer**.

![Les réglages](docs/reglages.png)

Modèles conseillés (OpenRouter) :

| Modèle | Nom à coller | Pour quoi |
|---|---|---|
| DeepSeek V4.1 Flash 1214 | `deepseek/deepseek-v4.1-flash-1214` | le défaut : rapide et très peu cher |
| Claude Sonnet 5.5 | `anthropic/claude-sonnet-5.5` | le plus fiable sur les longues tâches |
| Gemma 4 31B (gratuit) | `google/gemma-4-31b-it:free` | 100 % gratuit, voit l'écran |
| Nemotron 3.5 Super VL (gratuit) | `nvidia/nemotron-3.5-super-vl:free` | 100 % gratuit, voit l'écran |

Le modèle doit **voir les images** (l'écran lui est envoyé en capture). Sur [openrouter.ai/models](https://openrouter.ai/models), le bouton à côté du nom d'un modèle copie son nom exact.

![Copier le nom du modèle sur OpenRouter](docs/openrouter-modele.png)

## Utiliser

- **Ctrl+Espace**, écris ta tâche, **Entrée**. Lâche la souris : il travaille.
- **Tab** dans la barre = AUTO / MANUEL.
- **Ctrl+Espace** pendant une tâche, ou **Échap deux fois** = tout s'arrête.
- Tu peux dicter au lieu de taper avec n'importe quel outil de dictée (Wispr Flow, FreeFlow…).

Exemple :

> Va sur github.com/trending et lis les 10 dépôts du jour. Crée un nouveau Google Doc appelé « Idées » et écris les 5 plus intéressants, un par ligne. Arrête-toi quand c'est écrit.

## La mémoire des conversations

Chaque tâche terminée (ta demande, son résultat, ses actions clés) rejoint la conversation en cours. Quand tu lances la tâche suivante, SkyCraft la donne à l'agent avec ce qui a déjà été fait : tu peux enchaîner « Ajoute une colonne Likes », « Refais le titre en plus court »… sans tout réexpliquer.

- **+ Nouvelle** (ou **Ctrl+N** dans la barre) : nouvelle conversation, sans mémoire.
- **Historique** : la liste des 10 dernières conversations ; un clic pour la reprendre.
- Les conversations sont enregistrées sur ton PC, dans `%LOCALAPPDATA%\SkyCraft\conversations\`.

## Sécurité : à lire

- **Une capture de ton écran part chez le fournisseur du modèle** à chaque étape (OpenRouter et le modèle choisi). Ferme ce qui ne doit pas être vu.
- Il clique et tape **pour de vrai** sur ton écran principal. Ne touche pas la souris pendant une tâche (ça le met en pause).
- Pour tout ce qui est sensible (banque, e-mails importants, paiements, comptes pro) : **mode MANUEL**, et reste devant l'écran.
- Donne une **limite de crédit** à ta clé API sur OpenRouter.
- Les modèles se trompent : relis ce qu'il a fait.

## Fichiers

| Où | Quoi |
|---|---|
| `%LOCALAPPDATA%\SkyCraft\` | la barre, `modele.txt`, `mode.txt`, `consignes.txt`, `tokens.txt`, `conversations\`, `runs\` (journal des tâches) |
| `%APPDATA%\SkyCraft\` | les clés API, chiffrées pour ton compte Windows |
| `%USERPROFILE%\.config\freefall\config.toml` | réglages du moteur (écrit seulement s'il n'existe pas) |

## Dépannage

- **Rien ne se passe avec Ctrl+Espace** : un autre logiciel prend déjà ce raccourci (changement de langue, lanceur…). Libère-le, puis relance « SkyCraft » depuis le menu Démarrer.
- **Il clique à côté** : avec deux écrans, il travaille sur l'écran **principal** seulement. Mets la fenêtre dessus.
- **Il ne voit pas ma fenêtre Chrome** : ouvre Chrome avant (les consignes lui disent d'utiliser la fenêtre déjà ouverte avec Ctrl+T).

## Désinstaller

```powershell
irm https://raw.githubusercontent.com/AlanECE/skycraft/main/uninstall.ps1 | iex
```

## English

**SkyCraft** is a free, open-source alternative to OpenAI Skydive for Windows: press **Ctrl+Space**, type (or dictate) a task, and an AI agent sees your screen and clicks and types for you. It runs the open-source [Freefall](https://github.com/walidboulanouar/freefall) engine in live mode behind a launcher bar, with any model (OpenRouter, Anthropic, OpenAI), AUTO / MANUAL modes, per-conversation memory and history, a draggable bar, and a live token/cost readout.

Install (PowerShell):

```powershell
irm https://raw.githubusercontent.com/AlanECE/skycraft/main/install.ps1 | iex
```

Your screen is sent to the model provider at every step; use MANUAL mode for anything sensitive.

## Licence

MIT. SkyCraft est construit sur [Freefall](https://github.com/walidboulanouar/freefall) (MIT, © Freefall contributors). Ni SkyCraft ni ce dépôt ne sont affiliés à OpenAI ou à Freefall.
