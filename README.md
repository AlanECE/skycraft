<p align="center">
  <img src="assets/skycraft-256.png" width="128" height="128" alt="Icône de SkyCraft : un faucon gravé en piqué sur une tuile violette">
</p>

<h1 align="center">SkyCraft</h1>

<p align="center">
  <b>L'alternative gratuite et open source à Skydive d'OpenAI : une IA qui voit ton écran, clique et tape à ta place. Sur Windows.</b><br>
  Tu appuies sur <b>Ctrl+Espace</b>, tu écris (ou dictes) ce que tu veux, et l'agent le fait sur ton PC avec la vraie souris et le vrai clavier.<br>
  Avec un <b>modèle local 100 % gratuit</b>, hébergé automatiquement sur ta machine, ou avec ta clé API.
</p>

<p align="center">
  <a href="https://github.com/AlanECE/skycraft/releases/latest/download/SkyCraft-Setup.exe"><b>Télécharger SkyCraft-Setup.exe</b></a> · <a href="#installer">Installer</a> · <a href="#choisir-son-modèle">Choisir son modèle</a> · <a href="#utiliser">Utiliser</a> · <a href="#le-bouton-">Le bouton ?</a> · <a href="#sécurité--à-lire">Sécurité</a> · <a href="#english">English</a>
</p>

![La barre SkyCraft](docs/barre.png)

## Pourquoi SkyCraft

| | OpenAI Skydive | SkyCraft |
|---|---|---|
| Prix | ChatGPT Pro, 100 $ par mois minimum | **gratuit**, et **0 € pour de bon** avec un modèle local |
| Système | Mac uniquement | **Windows** |
| Modèles | OpenAI seulement | **n'importe lequel** : en local sur ta carte graphique (Gemma 4, Qwen, GPT-OSS), ou DeepSeek, Claude, GPT… par clé API |
| Code | fermé | **open source (MIT)** |
| Mémoire | — | **chaque conversation garde ce qui a été fait**, historique |

SkyCraft s'appuie sur le moteur open source [Freefall](https://github.com/walidboulanouar/freefall) (MIT). Sur Windows, Freefall 0.3.0 ne clique pas et ne tape pas (mode aperçu) : SkyCraft branche son mode live (`freefall.cli run --live`) derrière une vraie barre de lancement.

## Nouveau dans la 1.1

- **Modèle local 100 % gratuit** : SkyCraft regarde ta carte graphique et ta mémoire, te dit quels modèles ta machine fait tourner (« Recommandé », « Possible, lent », « Trop lourd ») et les installe en un clic. Aucune clé, aucun abonnement, et tes captures d'écran restent sur ton PC.
- **Compte Ollama** : connecte ton compte pour utiliser des modèles qui tournent sur leurs serveurs (DeepSeek V4.1 Flash, Gemma 4 31B), sans rien charger sur ta carte graphique.
- **Un bouton « ? »** dans la barre : à quoi sert l'outil, comment s'en servir, quel modèle choisir, et la liste de tes modèles installés avec un bouton **Supprimer** pour libérer le disque.
- **Un installeur `.exe`** avec une vraie interface, qui explique l'outil pendant l'installation.
- **Une nouvelle barre** : coins arrondis, police [Figtree](https://github.com/erikdkennedy/figtree), champ qui s'éclaire quand tu écris.

## Installer

### Le plus simple : l'installeur

1. Télécharge **[SkyCraft-Setup.exe](https://github.com/AlanECE/skycraft/releases/latest/download/SkyCraft-Setup.exe)** (1 Mo).
2. Double-clique dessus. Windows affiche « Windows a protégé votre ordinateur » : l'installeur n'est pas signé (un certificat coûte plusieurs centaines d'euros par an). Clique sur **Informations complémentaires**, puis **Exécuter quand même**.
3. Clique sur **Installer SkyCraft**. Pendant l'installation, l'écran t'explique comment l'outil marche.

![L'installeur de SkyCraft](docs/installeur.png)

| Pendant l'installation | À la fin |
|---|---|
| ![Les explications pendant l'installation](docs/installeur-diapos.png) | ![SkyCraft est prêt](docs/installeur-fin.png) |

L'installeur :

1. télécharge le moteur Freefall v0.3.0 depuis [ses releases officielles](https://github.com/walidboulanouar/freefall/releases/tag/v0.3.0), **vérifie son empreinte SHA-256** et l'installe (Windows te demande ton accord : le MSI n'est pas encore signé, donc « Éditeur inconnu ») ; s'il est déjà installé, il passe ;
2. installe SkyCraft dans `%LOCALAPPDATA%\SkyCraft` ;
3. crée les raccourcis (menu Démarrer, et si tu le veux le Bureau et le démarrage avec Windows) ;
4. l'ajoute dans **Paramètres > Applications**, pour le désinstaller comme n'importe quel logiciel.

Pour vérifier le fichier téléchargé, compare son empreinte avec celle de la page de la release (`SHA256SUMS.txt`) :

```powershell
Get-FileHash "$env:USERPROFILE\Downloads\SkyCraft-Setup.exe" -Algorithm SHA256
```

### Ou en une ligne de PowerShell

Ouvre **PowerShell** (touche Windows, tape `PowerShell`, Entrée) et colle :

```powershell
irm https://raw.githubusercontent.com/AlanECE/skycraft/main/install.ps1 | iex
```

Même résultat, sans l'interface. Les deux méthodes ferment l'ancienne barre et la remplacent : c'est aussi comme ça qu'on **met à jour** SkyCraft.

Ce qu'il te faut : Windows 10 ou 11 en 64 bits. Pour un modèle local, une carte graphique avec 6 Go de mémoire ou plus est conseillée (ça marche sans, en beaucoup plus lent). Sinon, une clé API.

### L'installeur à partir des sources

```powershell
powershell -ExecutionPolicy Bypass -File installer\build.ps1
```

Il compile `dist\SkyCraft-Setup.exe` avec le compilateur C# fourni dans Windows (.NET Framework 4) et écrit son empreinte dans `dist\SHA256SUMS.txt`.

## Choisir son modèle

**Ctrl+Espace** → clique sur le **rouage**. Cinq choix :

| Choix | Ce qu'il faut | Prix |
|---|---|---|
| **Modèle local · 100 % gratuit** | une carte graphique, c'est mieux | **0 €**, tout reste sur ton PC |
| **Compte Ollama** · modèles cloud | un compte gratuit sur [ollama.com](https://ollama.com) | gratuit dans leurs limites |
| **OpenRouter** · clé API | une clé sur [openrouter.ai](https://openrouter.ai) | quelques centimes par tâche, ou 0 € avec un modèle `:free` |
| **Anthropic** · clé API | une clé sur la console Anthropic | au token |
| **OpenAI** · clé API | une clé sur la plateforme OpenAI | au token |

### Modèle local, 100 % gratuit

Choisis **Modèle local**. SkyCraft affiche ta carte graphique, sa mémoire et ta mémoire vive, puis la liste des modèles avec, pour chacun, ce que ta machine en pense. Clique sur **Télécharger** : une fenêtre te dit ce qui va se passer (« cela va installer un modèle sur ta carte graphique pour utiliser l'outil »), sa taille et s'il tournera bien. Tu confirmes, la progression s'affiche, et le modèle est choisi.

![Le choix d'un modèle local](docs/modeles-locaux.png)

| Modèle | Taille | Pour qui |
|---|---|---|
| Gemma 4 E4B (Google) | 6,6 Go | léger et rapide |
| Gemma 4 12B (Google) | 7,7 Go | le bon équilibre |
| Qwen3-VL 8B (Alibaba) | 6,2 Go | très bon pour lire l'écran |
| Qwen 3.5 9B (Alibaba) | 6,6 Go | récent et polyvalent |
| Qwen3-VL 4B (Alibaba) | 3,3 Go | petites cartes graphiques |
| Gemma 4 26B (Google) | 16 Go | plus précis, grosse carte |
| Qwen 3.5 27B (Alibaba) | 17 Go | plus précis, grosse carte |
| Qwen3-VL 32B (Alibaba) | 21 Go | le plus précis en local |
| GPT-OSS 20B (OpenAI) | 14 Go | texte seul : **il ne voit pas l'écran**, déconseillé pour cliquer |

Le verdict compare la taille du modèle à ta machine : **Recommandé** s'il tient dans la mémoire de ta carte graphique, **Possible, lent** s'il déborde sur la mémoire vive, **Trop lourd** sinon. Avec une carte de 12 Go, les modèles de 6 à 8 Go sont le bon choix.

La première fois, SkyCraft installe aussi le moteur qui fait tourner les modèles sur ton PC ([Ollama](https://ollama.com), open source, depuis sa source officielle). Les modèles sont rangés dans `%USERPROFILE%\.ollama\models`.

Un modèle local est plus lent et moins précis qu'un gros modèle en ligne : pour les tâches longues, prends le plus gros que ta machine supporte, ou un modèle par clé API.

### Compte Ollama, modèles cloud

Choisis **Compte Ollama**, clique sur **Se connecter à mon compte Ollama** (le navigateur s'ouvre), puis télécharge un modèle de la liste. Ces modèles tournent sur les serveurs d'Ollama : ta carte graphique ne fait rien, mais **les captures d'écran partent chez eux**.

![Le compte Ollama](docs/compte-ollama.png)

### Clé API (OpenRouter, Anthropic, OpenAI)

Choisis le fournisseur, colle ta **clé API**, choisis le **modèle**, puis **Enregistrer**. La clé est chiffrée par Windows (DPAPI, liée à ton compte).

Modèles conseillés (OpenRouter) :

| Modèle | Nom à coller | Pour quoi |
|---|---|---|
| DeepSeek V4.1 Flash 1214 | `deepseek/deepseek-v4.1-flash-1214` | le défaut : rapide et très peu cher |
| Claude Sonnet 5.5 | `anthropic/claude-sonnet-5.5` | le plus fiable sur les longues tâches |
| Gemma 4 31B (gratuit) | `google/gemma-4-31b-it:free` | 100 % gratuit, voit l'écran |
| Nemotron 3.5 Super VL (gratuit) | `nvidia/nemotron-3.5-super-vl:free` | 100 % gratuit, voit l'écran |

Le modèle doit **voir les images** (l'écran lui est envoyé en capture). Sur [openrouter.ai/models](https://openrouter.ai/models), le bouton à côté du nom d'un modèle copie son nom exact.

![Copier le nom du modèle sur OpenRouter](docs/openrouter-modele.png)

### Et mon abonnement ChatGPT ou Claude ?

Pas pour l'instant, et ce n'est pas un oubli :

- **ChatGPT (Plus, Pro)** : le moteur Freefall passe par l'outil Codex d'OpenAI pour utiliser un abonnement, mais il refuse de le faire sur Windows (il ne peut pas y vérifier qui possède ses fichiers de connexion). SkyCraft ne contourne pas cette protection.
- **Claude (Pro, Max)** : Anthropic n'autorise pas les applications tierces à utiliser un abonnement Claude. Il faut une clé API Anthropic (ou passer par OpenRouter).

Le modèle local reste la solution à 0 €.

## Utiliser

- **Ctrl+Espace**, écris ta tâche, **Entrée**. Lâche la souris : il travaille.
- **Tab** dans la barre = AUTO / MANUEL.
- **Ctrl+Espace** pendant une tâche, ou **Échap deux fois** = tout s'arrête.
- Tu peux dicter au lieu de taper avec n'importe quel outil de dictée (Wispr Flow, FreeFlow…).

Exemple :

> Va sur github.com/trending et lis les 10 dépôts du jour. Crée un nouveau Google Doc appelé « Idées » et écris les 5 plus intéressants, un par ligne. Arrête-toi quand c'est écrit.

Ce qu'il y a dans la barre :

- **La mémoire des conversations** : la tâche suivante sait ce que l'agent vient de faire. « + Nouvelle » repart de zéro, « Historique » rouvre une ancienne conversation.
- **Glisser-déposer** : la poignée en bas au centre déplace la barre (le bandeau aussi). La position est retenue.
- **Deux modes** : AUTO (il agit seul) ou MANUEL (avant un envoi, un paiement ou une suppression, il te demande : Entrée = oui, N = non).
- **Un bandeau en bas de l'écran** qui dit ce qu'il fait, avec les tokens et un prix approximatif (« gratuit (local) » avec un modèle local).
- **Des consignes permanentes** ajoutées à chaque tâche (`consignes.txt`, modifiable).

## La mémoire des conversations

Chaque tâche terminée (ta demande, son résultat, ses actions clés) rejoint la conversation en cours. Quand tu lances la tâche suivante, SkyCraft la donne à l'agent avec ce qui a déjà été fait : tu peux enchaîner « Ajoute une colonne Likes », « Refais le titre en plus court »… sans tout réexpliquer.

- **+ Nouvelle** (ou **Ctrl+N** dans la barre) : nouvelle conversation, sans mémoire.
- **Historique** : la liste des 10 dernières conversations ; un clic pour la reprendre.
- Les conversations sont enregistrées sur ton PC, dans `%LOCALAPPDATA%\SkyCraft\conversations\`.

## Le bouton ?

Le **?** de la barre ouvre l'aide : ce que fait l'outil, comment s'en servir, quel modèle choisir, pourquoi pas d'abonnement ChatGPT ou Claude, et **la liste de tes modèles locaux installés**, avec leur taille et un bouton **Supprimer**. Un modèle supprimé libère tout de suite sa place sur le disque ; tu pourras le retélécharger plus tard.

![L'aide et la liste des modèles installés](docs/aide.png)

## Sécurité : à lire

- **Avec une clé API ou un compte Ollama, une capture de ton écran part chez le fournisseur du modèle** à chaque étape. Ferme ce qui ne doit pas être vu. **Avec un modèle local, rien ne quitte ton PC.**
- Il clique et tape **pour de vrai** sur ton écran principal. Ne touche pas la souris pendant une tâche (ça le met en pause).
- Pour tout ce qui est sensible (banque, e-mails importants, paiements, comptes pro) : **mode MANUEL**, et reste devant l'écran.
- Donne une **limite de crédit** à ta clé API.
- Les modèles se trompent, les petits modèles locaux plus souvent : relis ce qu'il a fait.

## Fichiers

| Où | Quoi |
|---|---|
| `%LOCALAPPDATA%\SkyCraft\` | la barre, ses polices, `modele.txt`, `mode.txt`, `consignes.txt`, `tokens.txt`, `conversations\`, `runs\` (journal des tâches) |
| `%APPDATA%\SkyCraft\` | les clés API, chiffrées pour ton compte Windows |
| `%USERPROFILE%\.config\freefall\config.toml` | réglages du moteur (écrit seulement s'il n'existe pas) |
| `%USERPROFILE%\.ollama\models\` | les modèles locaux téléchargés |

## Dépannage

- **Rien ne se passe avec Ctrl+Espace** : un autre logiciel prend déjà ce raccourci (changement de langue, lanceur…). Libère-le, puis relance « SkyCraft » depuis le menu Démarrer.
- **Il clique à côté** : avec deux écrans, il travaille sur l'écran **principal** seulement. Mets la fenêtre dessus.
- **Il ne voit pas ma fenêtre Chrome** : ouvre Chrome avant (les consignes lui disent d'utiliser la fenêtre déjà ouverte avec Ctrl+T).
- **Le modèle local est très lent** : il est trop gros pour ta carte graphique (« Possible, lent »). Prends un modèle « Recommandé », et ferme les jeux ou logiciels qui utilisent la carte.
- **Le téléchargement d'un modèle s'arrête** : relance-le, il reprend où il en était.

## Désinstaller

**Paramètres > Applications > SkyCraft > Désinstaller**, ou :

```powershell
irm https://raw.githubusercontent.com/AlanECE/skycraft/main/uninstall.ps1 | iex
```

Les modèles locaux ne sont pas supprimés avec SkyCraft : retire-les avant avec le bouton **?**, puis désinstalle **Ollama** dans Paramètres > Applications si tu ne t'en sers pas ailleurs.

## English

**SkyCraft** is a free, open-source alternative to OpenAI Skydive for Windows: press **Ctrl+Space**, type (or dictate) a task, and an AI agent sees your screen and clicks and types for you. It runs the open-source [Freefall](https://github.com/walidboulanouar/freefall) engine in live mode behind a launcher bar.

Version 1.1 adds a **100 % free local model** option: SkyCraft checks your GPU and memory, tells you which models fit (Gemma 4, Qwen3-VL, Qwen 3.5, GPT-OSS) and installs them in one click, so screenshots never leave your PC. It also supports an Ollama account (cloud models), API keys (OpenRouter, Anthropic, OpenAI), a **?** help panel that lists installed models with a Delete button, and a graphical installer. ChatGPT and Claude subscriptions are not supported: the engine refuses Codex sign-in on Windows, and Anthropic does not allow third-party apps to use Claude plans.

Install: download **[SkyCraft-Setup.exe](https://github.com/AlanECE/skycraft/releases/latest/download/SkyCraft-Setup.exe)** (unsigned: click *More info > Run anyway*), or in PowerShell:

```powershell
irm https://raw.githubusercontent.com/AlanECE/skycraft/main/install.ps1 | iex
```

With an API key or an Ollama account, your screen is sent to the model provider at every step; use MANUAL mode for anything sensitive.

## Licence

MIT. SkyCraft est construit sur [Freefall](https://github.com/walidboulanouar/freefall) (MIT, © Freefall contributors). Les modèles locaux tournent avec [Ollama](https://github.com/ollama/ollama) (MIT), installé depuis sa source officielle. La police [Figtree](https://github.com/erikdkennedy/figtree) est sous licence SIL Open Font License 1.1 (`assets/fonts/OFL.txt`). Ni SkyCraft ni ce dépôt ne sont affiliés à OpenAI, Anthropic, Google, Alibaba, Ollama ou Freefall.
