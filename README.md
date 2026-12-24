# AeroFlow 🫧

Un petit « FileFlows » maison : AeroFlow parcourt votre vidéothèque (films, séries…), affiche la taille, le codec, la résolution et le débit de chaque fichier, estime la place à gagner, puis réencode avec **ffmpeg** en **H.265**, **AV1** ou **AV2** (si votre ffmpeg sait le faire). Quand un GPU est passé au conteneur, il est utilisé.

- Serveur écrit en **[Blood](https://github.com/anomalyco/blood)** (v0.0.22) : `src/*.blood`
- Base de données **SQLite** via **bsqlite**, le moteur SQLite 3 écrit entièrement en Blood (`pkg/bsqlite` du dépôt Blood)
- Une interface web sans framework (`web/index.html`), habillée par des **thèmes CSS** interchangeables (voir [Thèmes](#thèmes))
- Tourne dans **Docker** (Ubuntu 24.04 + ffmpeg 6.1), pensé pour une stack **\*arr** (Sonarr, Radarr…)

## Démarrage rapide

```sh
DATA_ROOT=/data docker compose up -d --build
# puis ouvrez http://localhost:8080 et ajoutez vos bibliothèques
```

| Votre machine | Commande |
|---|---|
| CPU seul | `docker compose up -d --build` |
| GPU NVIDIA | `docker compose -f docker-compose.yml -f docker-compose.nvidia.yml up -d --build` |
| GPU Intel / AMD | `docker compose -f docker-compose.yml -f docker-compose.vaapi.yml up -d --build` |

Pour NVIDIA, l'hôte doit avoir le pilote NVIDIA et le **NVIDIA Container Toolkit**.

## Dans une stack *arr

- **Même montage que Sonarr / Radarr.** Montez la même racine (`/data` dans le guide TRaSH) au même endroit. Les chemins sont alors identiques dans tous les conteneurs.
- **Bibliothèques dynamiques.** Rien à déclarer dans l'environnement : ajoutez, renommez, désactivez ou retirez vos bibliothèques depuis l'interface, avec un explorateur de dossiers (par exemple `/data/media/movies` en films, `/data/media/tv` en séries). Elles sont enregistrées dans la base. Deux bibliothèques ne peuvent pas se chevaucher, et retirer une bibliothèque ne supprime aucun fichier.
- **`PUID` / `PGID` / `UMASK`**, comme les images linuxserver.io. Mettez les mêmes valeurs que vos autres conteneurs : les fichiers convertis appartiennent alors au même utilisateur, et Sonarr / Radarr peuvent toujours les renommer ou les remplacer. L'accès GPU (`/dev/dri`) est conservé automatiquement.
- **Attention au remplacement.** Avec « Remplacer l'original », un `film.mp4` devient `film.mkv`. Lancez ensuite un « Rescan » dans Sonarr / Radarr pour qu'ils voient le nouveau fichier.

## Utilisation

1. Ajoutez vos bibliothèques (**+ ajouter**). Chaque ajout lance l'analyse de ce dossier ; les fichiers déjà connus et inchangés ne sont pas réanalysés.
   - **Analyser** sur une bibliothèque, ou **analyser ce dossier** dans l'explorateur, réanalyse seulement ce dossier (par exemple une série après un nouvel épisode).
   - **Relancer l'analyse** reprend toutes les bibliothèques actives.
2. Le filtre **À optimiser** montre les vidéos en H.264, MPEG-4, MPEG-2, VC-1, etc. Triez par taille et cochez ce que vous voulez convertir.
3. Choisissez le codec, l'encodeur (**Automatique** prend le premier qui marche, GPU en premier), la qualité et la vitesse, puis **Convertir**.
4. La file d'attente affiche la progression, la vitesse, le temps restant et le gain final. Vous pouvez annuler une tâche ou la relancer.

Pendant l'encodage, ffmpeg écrit dans un fichier caché (`.nom.aeroflow-<id>.mkv`) à côté de la source. Ensuite :

- si le résultat **n'est pas plus léger**, il est supprimé et l'original est conservé (la tâche est marquée « Ignoré ») ;
- sinon, avec **Remplacer l'original**, la source est supprimée et remplacée par `nom.mkv` ;
- sans cette option, une copie `nom.x265.mkv` ou `nom.av1.mkv` est créée à côté.

Toutes les pistes audio, sous-titres et pièces jointes sont copiées telles quelles. Seule la vidéo est réencodée, en MKV.

## Thèmes

Un thème = **un fichier CSS** chargé après le style de base de la page. Le bouton **🎨 Thème** liste les thèmes disponibles et change d'apparence instantanément. Le choix est mémorisé dans le navigateur (cookie `aeroflow_theme`).

Thèmes intégrés (`web/themes/`) :
- **Frutiger Aero** (`aero.css`) : ciel, herbe, bulles, verre dépoli, boutons « aqua ».
- **Blood** (`blood.css`) : la DA de [blood-lang.org](https://blood-lang.org). Fond noir, encre rouge `#dc1f3a`, logo Anton, monospace, marqueurs tamponnés, barres hachurées, titres en colonne à gauche.

**Créer son thème** : *🎨 Thème ▸ Gérer les thèmes…*
- **+ Nouveau thème** part d'un modèle qui ne fait que redéfinir les variables du style de base (`--bg`, `--fg`, `--accent`, `--card-bg`, `--radius`, `--font`, couleurs des graphiques `--pie-*`…). Une quinzaine de lignes suffisent pour un thème complet.
- **Dupliquer** Aero ou Blood pour tout restyler (mises en page, décor, polices).
- **Importer un .css**, ou **Télécharger** un thème pour le partager.
- L'**aperçu en direct** applique le CSS à la page pendant que vous tapez. Les thèmes perso sont enregistrés dans la base SQLite. Les thèmes intégrés ne se modifient pas : dupliquez-les.

La page fournit des ressources SVG que les thèmes peuvent utiliser : le filtre `#stamp` (bords tamponnés), le motif `#hatch` (hachures) et le dégradé `#aquafill`.

> Un thème perso est du CSS servi à tous les navigateurs de l'instance. Comme le reste de l'interface, il n'y a pas d'authentification : n'exposez pas AeroFlow sur Internet sans proxy authentifié.

## Statistiques

L'onglet **Statistiques** (`#stats`) affiche :

- le total libéré, le nombre de conversions, le gain moyen et le record ;
- une courbe de l'espace gagné cumulé au fil du temps. Les conversions faites avant la version 0.2 n'ont pas de date et apparaissent « avant le suivi » ;
- le gain de chaque fichier, rangé comme sur le disque : bibliothèque ▸ série ▸ saison ▸ épisodes, dépliable. Un film seul dans son dossier (`Heat (1995)/Heat (1995).mkv`) tient sur une ligne. Les séries et les films se trient par gain, par % ou par nom ; les saisons et épisodes restent dans l'ordre. Chaque dossier a un lien **analyser**.

## Encodeurs

Au démarrage, AeroFlow fait un essai d'encodage de 8 images avec chaque encodeur. Seuls ceux qui fonctionnent réellement sont proposés (un encodeur listé par ffmpeg peut ne pas marcher sans son GPU ou son pilote).

| Codec | GPU | CPU |
|---|---|---|
| H.265 | `hevc_nvenc`, `hevc_qsv`, `hevc_vaapi` | `libx265` (10 bits) |
| AV1 | `av1_nvenc` (RTX 40+), `av1_qsv` (Arc), `av1_vaapi` | `libsvtav1` (10 bits), `libaom-av1` |
| AV2 | — | détecté si présent (`libavm`…) |

**Avant de convertir, l'interface dit où le travail se fera.** Chaque codec porte une étiquette GPU ou CPU, et un encart indique le matériel exact (nom du GPU lu par `nvidia-smi` ou `vainfo`). Quand un codec part sur le processeur alors qu'un GPU est présent, l'encart explique pourquoi. Exemple : une GTX 1060 encode le H.265 en NVENC mais pas l'AV1, qui demande une RTX 40xx ; l'AV1 passe donc sur le CPU (SVT-AV1), bien plus lentement. Le bouton Convertir, le message de confirmation et la file d'attente rappellent aussi GPU ou CPU.

Valeurs de qualité conseillées pour garder une qualité identique à l'œil : **H.265 ≈ 22-24**, **AV1 ≈ 28-32**. Plus la valeur est basse, meilleure est la qualité et plus le fichier est gros.

> **AV2** : la spécification existe, mais aucune version stable de ffmpeg n'intègre encore d'encodeur AV2. Le bouton AV2 reste grisé tant que le ffmpeg du conteneur n'en propose pas. Si vous compilez un ffmpeg avec l'encodeur de référence AVM, AeroFlow le détectera.

## Configuration (variables d'environnement)

| Variable | Défaut | Rôle |
|---|---|---|
| `AEROFLOW_PORT` | `8080` | port HTTP |
| `AEROFLOW_BROWSE_ROOT` | `/data` | l'explorateur de dossiers ne remonte pas au-dessus |
| `AEROFLOW_MEDIA_DIR` | — | facultatif : crée une première bibliothèque à la toute première installation |
| `PUID` / `PGID` | `1000` | utilisateur et groupe du processus (`0` = root) |
| `UMASK` | `002` | droits des fichiers créés |
| `AEROFLOW_DATA_DIR` | `/config` | base SQLite `aeroflow.db` (bibliothèques, historique, cache) |
| `AEROFLOW_WEB_DIR` | `/app/web` | dossier contenant `index.html` |
| `AEROFLOW_DISABLE_GPU` | `0` | `1` = encodeurs logiciels uniquement |
| `AEROFLOW_THEME` | `aero` | thème par défaut des navigateurs qui n'en ont pas choisi (`aero`, `blood` ou `perso-N`) |

## Persistance

Tout est stocké dans `/config/aeroflow.db`, un vrai fichier SQLite 3 écrit par bsqlite. Vous pouvez l'ouvrir avec `sqlite3` ou DB Browser, de préférence quand AeroFlow est arrêté.

- **`libraries`** : les bibliothèques (nom, dossier, type, activée).
- **`themes`** : les thèmes perso (nom, CSS).
- **`jobs`** : la file et l'historique des conversions, avec leur date de fin.
- **`media`** : le résultat du dernier scan. Il sert de cache ffprobe : au redémarrage, la bibliothèque s'affiche tout de suite et seuls les fichiers nouveaux ou modifiés (taille ou date) sont réanalysés.

Chaque sauvegarde réécrit une table dans une transaction (`BEGIN … COMMIT`). Un arrêt brutal laisse donc l'ancienne ou la nouvelle version, jamais un fichier à moitié écrit. Un thread dédié est le seul à écrire dans la base : les requêtes HTTP, l'analyse et l'encodage marquent l'état comme modifié, et il l'enregistre dans la demi-seconde, même pendant un long encodage.

Une tâche interrompue par un arrêt du conteneur repart automatiquement depuis le début. Les fichiers temporaires `.nom.aeroflow-<id>.mkv` laissés par un arrêt brutal sont supprimés au scan suivant, sauf s'ils appartiennent à une tâche qui va reprendre. Un ancien `history.json` (AeroFlow 0.1.0) est importé une fois, puis renommé en `history.json.migrated`.

> bsqlite est, comme Blood, en pré-alpha. Il passe la suite ACID du projet, mais sauvegardez `aeroflow.db` si l'historique compte pour vous.

## Architecture

```
src/main.blood    démarrage, configuration, threads, serveur HTTP (arrêt propre sur SIGTERM)
src/api.blood     routes REST + page web
src/store.blood   persistance SQLite (bsqlite) : bibliothèques, tâches, cache, migrations ; thread d'écriture
docker/entrypoint.sh  PUID/PGID/UMASK et groupes GPU
src/scan.blood    parcours des bibliothèques (complet ou un seul dossier), ffprobe, thread d'analyse
src/encode.blood  détection GPU/encodeurs, arguments ffmpeg, thread d'encodage, progression
src/model.blood   types partagés et utilitaires texte
web/index.html    la page : structure, style de base (variables), JavaScript
web/themes/*.css  thèmes intégrés : aero.css, blood.css (polices Anton + IBM Plex Mono via Google Fonts, repli Impact/Menlo hors ligne)
```

Les requêtes HTTP ne font que lire ou marquer l'état ; les tâches longues tournent dans les deux autres threads. Les tâches sont traitées **une à la fois**, pour ne pas saturer une session GPU.

Quatre threads partagent l'état : le serveur HTTP, l'analyseur, l'encodeur et l'écrivain de la base.

API :
- infos et vidéos : `GET /api/info`, `GET /api/library`, `GET /api/stats`
- analyse : `POST /api/scan` (`{path}` facultatif = un seul dossier)
- bibliothèques : `GET /api/libraries`, `POST /api/libraries` (`{name, path, kind}`), `PUT /api/libraries/{id}` (`{name, kind, enabled}`), `DELETE /api/libraries/{id}`
- explorateur : `POST /api/browse` (`{path}`)
- thèmes : `GET /theme.css` (thème du navigateur), `GET /themes/{id}`, `GET /api/themes`, `GET /api/themes/{id}`, `POST /api/themes` (`{name, css}`), `PUT /api/themes/{id}`, `DELETE /api/themes/{id}`
- conversions : `GET /api/jobs`, `POST /api/jobs` (`{paths, codec, encoder, quality, preset, replace}`), `POST /api/jobs/{id}/cancel`, `POST /api/jobs/{id}/retry`, `POST /api/jobs/clear`
- santé : `GET /healthz`

## Développement sans Docker

```sh
# compilateur Blood : https://github.com/anomalyco/blood/releases (clang 16+ requis)
blood check && blood test
blood build aeroflow.main -o aeroflow
AEROFLOW_MEDIA_DIR=~/Videos AEROFLOW_DATA_DIR=./config AEROFLOW_WEB_DIR=./web ./aeroflow
```

## À savoir

- Blood est en **pré-alpha** (sortie publique le 22/12/2026) : son API peut changer d'une version à l'autre. La version est fixée dans le `Dockerfile` (`BLOOD_VERSION`).
- Sur amd64, le **compilateur** Blood demande un CPU avec AVX2 (Haswell / Zen ou plus récent) pour construire l'image. Le binaire produit tourne sur n'importe quel x86-64.
- L'interface n'a **pas d'authentification**. Ne l'exposez pas sur Internet sans proxy authentifié : elle peut supprimer des fichiers originaux.
