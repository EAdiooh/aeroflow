# AeroFlow 🫧

Un petit « FileFlows » maison : AeroFlow parcourt votre vidéothèque (films, séries…), affiche la taille, le codec, la résolution et le débit de chaque fichier, estime la place à gagner, puis réencode avec **ffmpeg** en **H.265**, **AV1** ou **AV2** (si votre ffmpeg sait le faire). Quand un GPU est passé au conteneur, il est utilisé.

- Serveur écrit en **[Blood](https://github.com/anomalyco/blood)** (v0.0.22) : `src/*.blood`
- Base de données **SQLite** via **bsqlite**, le moteur SQLite 3 écrit entièrement en Blood (`pkg/bsqlite` du dépôt Blood)
- Deux interfaces web, sans framework :
  - **Frutiger Aero** : `web/index.html`, servie sur `/aero`
  - **Blood** : `web/blood.html`, servie sur `/blood`. Elle reprend la DA de [blood-lang.org](https://blood-lang.org) : fond noir, encre rouge `#dc1f3a`, logo Anton, texte monospace, marqueurs « tamponnés », barres hachurées, sections avec titre à gauche.
  - `/` sert celle choisie par `AEROFLOW_THEME`
- Tourne dans **Docker** (Ubuntu 24.04 + ffmpeg 6.1)

## Démarrage rapide

```sh
MEDIA_PATH=/chemin/vers/vos/videos docker compose up -d --build
# puis ouvrez http://localhost:8080
```

| Votre machine | Commande |
|---|---|
| CPU seul | `docker compose up -d --build` |
| GPU NVIDIA | `docker compose -f docker-compose.yml -f docker-compose.nvidia.yml up -d --build` |
| GPU Intel / AMD | `RENDER_GID=$(getent group render \| cut -d: -f3) docker compose -f docker-compose.yml -f docker-compose.vaapi.yml up -d --build` |

Pour NVIDIA, l'hôte doit avoir le pilote NVIDIA et le **NVIDIA Container Toolkit**.

## Utilisation

1. Au démarrage, AeroFlow analyse `/media` (le bouton **Analyser** relance l'analyse). Les fichiers déjà connus et inchangés ne sont pas réanalysés.
2. Le filtre **À optimiser** montre les vidéos en H.264, MPEG-4, MPEG-2, VC-1, etc. Triez par taille et cochez ce que vous voulez convertir.
3. Choisissez le codec, l'encodeur (**Automatique** prend le premier qui marche, GPU en premier), la qualité et la vitesse, puis **Convertir**.
4. La file d'attente affiche la progression, la vitesse, le temps restant et le gain final. Vous pouvez annuler une tâche ou la relancer.

Pendant l'encodage, ffmpeg écrit dans un fichier caché (`.nom.aeroflow-<id>.mkv`) à côté de la source. Ensuite :

- si le résultat **n'est pas plus léger**, il est supprimé et l'original est conservé (la tâche est marquée « Ignoré ») ;
- sinon, avec **Remplacer l'original**, la source est supprimée et remplacée par `nom.mkv` ;
- sans cette option, une copie `nom.x265.mkv` ou `nom.av1.mkv` est créée à côté.

Toutes les pistes audio, sous-titres et pièces jointes sont copiées telles quelles. Seule la vidéo est réencodée, en MKV.

## Encodeurs

Au démarrage, AeroFlow fait un essai d'encodage de 8 images avec chaque encodeur. Seuls ceux qui fonctionnent réellement sont proposés (un encodeur listé par ffmpeg peut ne pas marcher sans son GPU ou son pilote).

| Codec | GPU | CPU |
|---|---|---|
| H.265 | `hevc_nvenc`, `hevc_qsv`, `hevc_vaapi` | `libx265` (10 bits) |
| AV1 | `av1_nvenc` (RTX 40+), `av1_qsv` (Arc), `av1_vaapi` | `libsvtav1` (10 bits), `libaom-av1` |
| AV2 | — | détecté si présent (`libavm`…) |

Valeurs de qualité conseillées pour garder une qualité identique à l'œil : **H.265 ≈ 22-24**, **AV1 ≈ 28-32**. Plus la valeur est basse, meilleure est la qualité et plus le fichier est gros.

> **AV2** : la spécification existe, mais aucune version stable de ffmpeg n'intègre encore d'encodeur AV2. Le bouton AV2 reste grisé tant que le ffmpeg du conteneur n'en propose pas. Si vous compilez un ffmpeg avec l'encodeur de référence AVM, AeroFlow le détectera.

## Configuration (variables d'environnement)

| Variable | Défaut | Rôle |
|---|---|---|
| `AEROFLOW_PORT` | `8080` | port HTTP |
| `AEROFLOW_MEDIA_DIR` | `/media` | racine de la vidéothèque |
| `AEROFLOW_DATA_DIR` | `/config` | base SQLite `aeroflow.db` |
| `AEROFLOW_WEB_DIR` | `/app/web` | dossier contenant `index.html` |
| `AEROFLOW_DISABLE_GPU` | `0` | `1` = encodeurs logiciels uniquement |
| `AEROFLOW_THEME` | `aero` | interface servie sur `/` : `aero` ou `blood` |

## Persistance

Tout est stocké dans `/config/aeroflow.db`, un vrai fichier SQLite 3 écrit par bsqlite. Vous pouvez l'ouvrir avec `sqlite3` ou DB Browser, de préférence quand AeroFlow est arrêté.

- **`jobs`** : la file et l'historique des conversions.
- **`videos`** : le résultat du dernier scan. Il sert de cache ffprobe : au redémarrage, la bibliothèque s'affiche tout de suite et seuls les fichiers nouveaux ou modifiés (taille ou date) sont réanalysés.

Chaque sauvegarde réécrit une table dans une transaction (`BEGIN … COMMIT`). Un arrêt brutal laisse donc l'ancienne ou la nouvelle version, jamais un fichier à moitié écrit. Seul le thread d'encodage écrit dans la base : les requêtes HTTP marquent l'état comme modifié, et ce thread l'enregistre dans la demi-seconde.

Une tâche interrompue par un arrêt du conteneur repart automatiquement depuis le début. Les fichiers temporaires `.nom.aeroflow-<id>.mkv` laissés par un arrêt brutal sont supprimés au scan suivant, sauf s'ils appartiennent à une tâche qui va reprendre. Un ancien `history.json` (AeroFlow 0.1.0) est importé une fois, puis renommé en `history.json.migrated`.

> bsqlite est, comme Blood, en pré-alpha. Il passe la suite ACID du projet, mais sauvegardez `aeroflow.db` si l'historique compte pour vous.

## Architecture

```
src/main.blood    démarrage, configuration, threads, serveur HTTP (arrêt propre sur SIGTERM)
src/api.blood     routes REST + page web
src/store.blood   persistance SQLite (bsqlite) : tables jobs et videos, migration JSON
src/scan.blood    parcours récursif du dossier, ffprobe, thread d'analyse
src/encode.blood  détection GPU/encodeurs, arguments ffmpeg, thread d'encodage, progression
src/model.blood   types partagés et utilitaires texte
web/index.html    interface Frutiger Aero
web/blood.html    interface DA Blood (polices Anton + IBM Plex Mono via Google Fonts, repli Impact/Menlo hors ligne)
```

Trois fils d'exécution partagent un état protégé par un `Mutex` : le serveur HTTP, l'analyseur et l'encodeur. Les requêtes HTTP ne font que lire ou marquer l'état ; les tâches longues tournent dans les deux autres threads. Les tâches sont traitées **une à la fois**, pour ne pas saturer une session GPU.

API : `GET /api/info`, `GET /api/library`, `POST /api/scan`, `GET /api/jobs`, `POST /api/jobs` (`{paths, codec, encoder, quality, preset, replace}`), `POST /api/jobs/{id}/cancel`, `POST /api/jobs/{id}/retry`, `POST /api/jobs/clear`, `GET /healthz`.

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
