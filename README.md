# AeroFlow 🫧

A small home-grown "FileFlows": AeroFlow walks your video library (movies, TV shows…), shows the size, codec, resolution and bitrate of every file, estimates how much space you could save, then re-encodes with **ffmpeg** to **H.265**, **AV1** or **AV2** (when your ffmpeg can). When a GPU is passed into the container, it is used.

- Server written in **[Blood](https://github.com/anomalyco/blood)** (v0.0.22): `src/*.blood`
- **SQLite** database through **bsqlite**, the SQLite 3 engine written entirely in Blood (`pkg/bsqlite` in the Blood repository)
- One framework-free web page (`web/index.html`) dressed by interchangeable **CSS themes** (see [Themes](#themes)), in **French or English** (FR · EN switch, remembered per browser)
- Runs in **Docker** (Ubuntu 24.04 + ffmpeg 6.1) and is built to sit in an **\*arr** stack (Sonarr, Radarr…)

## Quick start

```sh
cp .env.example .env      # set DATA_ROOT, PUID / PGID, port…
docker compose up -d --build
# then open http://localhost:8080 and add your libraries
```

`.env.example` lists every setting `docker-compose.yml` reads: `DATA_ROOT`, `CONFIG_DIR`, `HOST_PORT`, `PUID`, `PGID`, `UMASK`, `TZ`, `AEROFLOW_THEME`, `AEROFLOW_DISABLE_GPU`.

| Your machine | Command |
|---|---|
| CPU only | `docker compose up -d --build` |
| NVIDIA GPU | `docker compose -f docker-compose.yml -f docker-compose.nvidia.yml up -d --build` |
| Intel / AMD GPU | `docker compose -f docker-compose.yml -f docker-compose.vaapi.yml up -d --build` |

For NVIDIA, the host needs the NVIDIA driver and the **NVIDIA Container Toolkit**.

## Unraid

AeroFlow ships an Unraid template (`unraid/aeroflow.xml`) and a prebuilt image, `ghcr.io/eadiooh/aeroflow:latest`, published by GitHub Actions on every push to `main`.

**Install**
1. *Docker ▸ Add Container ▸ Template repositories*: add `https://github.com/EAdiooh/aeroflow`, save, then pick **AeroFlow** in the template list.
   Alternatively, copy `unraid/aeroflow.xml` to `/boot/config/plugins/dockerMan/templates-user/my-aeroflow.xml` on the flash drive.
2. Check the paths:

| Setting | Default | |
|---|---|---|
| Media share → `/data` | `/mnt/user/data` | the same share Sonarr / Radarr use (TRaSH layout) |
| Appdata → `/config` | `/mnt/user/appdata/aeroflow` | database and ffmpeg logs |
| Web UI port | `8080` | |
| `PUID` / `PGID` / `UMASK` | `99` / `100` / `002` | Unraid's `nobody:users`, like your other containers |

3. Open the Web UI and add your libraries (for example `/data/media/movies` and `/data/media/tv`).

**NVIDIA GPU** (e.g. a GTX 1060)
1. Install the **Nvidia-Driver** plugin from Community Applications and reboot if asked.
2. In the container: add `--runtime=nvidia` to **Extra Parameters** (advanced view).
3. Set `NVIDIA_VISIBLE_DEVICES` to your GPU UUID, shown on the Nvidia-Driver plugin page (or `all`). Keep `NVIDIA_DRIVER_CAPABILITIES` at `compute,video,utility`.
4. The status bar should show **NVIDIA** in green after the encoder test. The conversion panel then tells you which codecs run on the card. A GTX 1060 does H.265 on NVENC, while AV1 falls back to the CPU.

**Intel Quick Sync / AMD**
1. Install **Intel-GPU-TOP** (Intel) or **Radeon-TOP** (AMD); they load the driver and expose `/dev/dri`.
2. At the bottom of the container form: **Add another Path, Port, Variable, Label or Device** ▸ Config Type **Device** ▸ Value `/dev/dri`. The render group is joined automatically at startup. (The template has no empty device field on purpose: Unraid would pass `--device=''` and Docker refuses to start.)

**Updating**: *Docker ▸ Check for Updates* pulls the newest `latest` image.

> The GitHub package is private the first time it is published. Make it public once (*GitHub ▸ your profile ▸ Packages ▸ aeroflow ▸ Package settings ▸ Change visibility*) so Unraid can pull it without logging in.

## In an *arr stack

- **Same mount as Sonarr / Radarr.** Mount the same root (`/data` in the TRaSH guides) at the same place, so paths are identical in every container.
- **Libraries are managed from the UI.** Nothing to declare in the environment: add, rename, disable or remove libraries from the web interface, with a folder browser (for example `/data/media/movies` as movies, `/data/media/tv` as TV shows). They are stored in the database. Two libraries cannot overlap, and removing a library never deletes a file.
- **`PUID` / `PGID` / `UMASK`**, like linuxserver.io images. Use the same values as your other containers: converted files then belong to the same user, so Sonarr / Radarr can still rename or replace them. GPU access (`/dev/dri`) is kept automatically.
- **Mind the replace option.** With "Remplacer l'original" (replace original), `movie.mp4` becomes `movie.mkv`. Run a "Rescan" in Sonarr / Radarr afterwards so they pick up the new file.

## Usage

The interface has four views: **Bibliothèque** (library), **File** (queue), **Statistiques** and **Réglages** (settings). On a phone the navigation moves to the bottom of the screen. An activity line in the header shows the running job everywhere: name, progress, speed, time left, GPU or CPU. Click it to open the queue. The browser tab title shows the progress too, and a notification can announce finished conversions.

1. **First run**: a short guide walks you through adding a library (in *Réglages*), waiting for the scan and picking a default profile suited to your GPU.
2. **Library**: tick videos (or a whole season with **Grouper par série**), then use the bar at the bottom. It converts with the chosen **profile** in one click; **Ajuster…** opens a side panel to tweak the settings for this conversion only, or save them as a new profile. The **État** (state) column shows queued, running and copies to review. Shortcuts: `/` search, `↑ ↓` move, `Space` select, `Enter` convert, `Esc` unselect.
   - **Analyser** on a library (Réglages), or **analyser ce dossier** in the folder browser or the statistics, rescans only that folder.
3. **Queue**: the running job in full (progress, speed, time left, bytes written, encoder, live log), the waiting jobs in processing order (**▲ En premier** moves one ahead, **Tout annuler**), and the whole history with filters (done, copies to review, skipped, failed, cancelled), **Relancer les échecs** and **Vider terminées**.
4. **Settings**: conversion **profiles** (codec, encoder, quality, speed, replace or copy, seeding / light / Dolby Vision handling, GPU decoding; one is the default), libraries, theme, language, notifications, **animations**, and an *About* block. Decorative motion (moving bubbles, shines, blinking dots) is off by default so the page leaves the graphics card idle; turn it on in *Réglages ▸ Apparence* if you like.

Three profiles come ready on a fresh install: *H.265 équilibré* (default), *Séries rapide* (fast, replaces the original) and *Films AV1 qualité*. Every job records the profile it used.

While encoding, ffmpeg writes to a hidden file (`.name.aeroflow-<id>.mkv`) next to the source. Then:

- if the result is **not smaller**, it is deleted and the original is kept (the job is marked "Ignoré", skipped);
- otherwise, with **replace original**, the source is deleted and replaced by `name.mkv`;
- without that option, a copy `name.x265.mkv` or `name.av1.mkv` is written next to it.

Every audio, subtitle and attachment track is copied as is. Only the video is re-encoded, into MKV.

### Copies to review

Without "replace original", the converted copy sits next to the original until you decide. The **Copies à valider** block (shown when there are any) lists every such pair, and each finished copy-mode job carries the same two buttons:

- **Valider** (keep): deletes the original and renames the copy to the original's name (`name.mkv`). No re-encode. The saving moves from pending to freed, or to held if the original was seeding.
- **Supprimer la copie** (delete the copy): removes the copy, keeps the original, and drops the pending saving.
- **Tout valider / Tout supprimer** handle the whole list.

Orphan copies are listed too: an `.x265.mkv` / `.av1.mkv` / `.av2.mkv` next to a file with the same name, with no known job (for example after a database reset). Keeping an orphan adds it to the statistics.

### Safety nets

- **HDR is preserved.** Scans detect HDR10, HLG and Dolby Vision (badge and "HDR" filter). HDR10 / HLG sources are encoded in 10-bit with their BT.2020 / PQ or HLG colour tags. With x265 and SVT-AV1, the mastering display and MaxCLL / MaxFALL metadata are copied too. GPU encoders keep the 10-bit output and colour tags; ffmpeg 6.1 does not pass the mastering metadata to them.
- **Dolby Vision is skipped by default**: its DV layer would be lost (the HDR10 base would remain). Tick "Convertir aussi le Dolby Vision" to convert anyway.
- **Already light files are skipped by default.** Under 8 Mb/s in 4K, 5 Mb/s in 1440p, 3 Mb/s in 1080p, 1.5 Mb/s in 720p and 0.8 Mb/s below, re-encoding saves little and costs quality. They show a "léger" (light) tag and have their own filter. This uses the overall file bitrate, audio included.
- **Seeding files are skipped by default.** In an *arr setup, media are usually hard links (or symlinks) to the files your torrent client seeds. A converted file can no longer be seeded, and replacing the original frees **no space** while the torrent copy exists: you end up with both files. AeroFlow reads each file's link count and symlink state at every scan. When the browse root is not `/`, it also finds the other path (e.g. `/data/torrents/movies/…`). Such files get a "seed" tag with that path, have their own filter and leave "À optimiser". Tick off "Ignorer les fichiers en seed" to convert them anyway: the torrent copy is left untouched and keeps seeding. Symlinks must point to paths that exist inside the container, which is the case when AeroFlow mounts `/data` like the *arr apps. A symlink whose target cannot be reached is skipped.
- **Honest space accounting.** "Espace libéré" only counts space really given back to the disk. A replaced original still alive through a torrent link counts as *pending* until the torrent is removed, and it moves to freed by itself. A copy-mode result counts as pending too, while the original is still next to it.
- **Disk space is checked** before each job: the folder must have room for a temporary file as big as the source, plus a margin. Otherwise the job fails with a clear message.
- **Early stop**: if the converted file grows bigger than the source while encoding, ffmpeg is stopped and the original kept.

### GPU decoding

With "Décodage GPU" (on by default), the source is decoded on the GPU too: CUDA for NVIDIA, VA-API for Intel / AMD. This also applies to CPU encoders, so an AV1 software encode on a GTX 1060 still decodes on the card. If a job fails with hardware decoding, it is retried automatically with software decoding, and the log says so.

### ffmpeg logs

Every job keeps its log: the full ffmpeg command, ffmpeg's output and AeroFlow's notes (encoder, HDR metadata, retries). Open it with **Journal** in the queue, live while the job runs, or download it. Logs live in `/config/logs/` and are deleted when you clear finished jobs. Clearing only hides finished jobs from the queue: they stay in the history the statistics are built from.

## Themes

A theme is **one CSS file** loaded after the page's base style. The **🎨 Thème** button lists the available themes and switches instantly. The choice is remembered per browser (`aeroflow_theme` cookie).

Built-in themes (`web/themes/`):
- **Frutiger Aero** (`aero.css`): sky, grass, bubbles, frosted glass, glossy "aqua" buttons.
- **Frutiger Metro** (`metro.css`): the vector look of 2004-2013. A lime poster with sun rays, rainbow curls, target circles, shooting stars and black ornaments; the glossy teal banner with thin white type; saturated glossy tiles and a rainbow edge on the cards.
- **Vector Garden** (`vectorgarden.css`): the floral branch of Frutiger Metro. A white ground, lime grass, a pink tulip, line-art dandelions, thin rings and pastel butterflies (they flutter when *Animations* is on).
- **Orbe 2001** (`orb.css`): inspired by early-2000s console dashboards. Near-black green fog, glowing translucent tubes, a lit orb with rings, acid-green jelly capsules. With *Animations* on, the orb turns and pulses, the fog drifts and the active tab breathes.
- **Blood** (`blood.css`): the art direction of [blood-lang.org](https://blood-lang.org). Black ground, red ink `#dc1f3a`, Anton wordmark, monospace text, stamped markers, hatched bars, section titles in a left column.

**Making your own theme**: *🎨 Thème ▸ Gérer les thèmes…*
- **+ Nouveau thème** starts from a template that only redefines the base style's variables (`--bg`, `--fg`, `--accent`, `--card-bg`, `--radius`, `--font`, chart colours `--pie-*`…). About fifteen lines make a complete theme.
- **Dupliquer** (duplicate) a built-in theme to restyle everything: layout, decoration, fonts.
- **Import a .css** file, or **download** a theme to share it.
- **Live preview** applies the CSS to the page as you type. Custom themes are stored in the SQLite database. Built-in themes cannot be edited: duplicate them instead.

The decoration of every built-in theme is still unless *Réglages ▸ Apparence ▸ Animations* is on: the page then leaves the graphics card idle.

The page provides SVG resources themes can use: the `#stamp` filter (rough stamped edges), the `#hatch` pattern and the `#aquafill` gradient.

> A custom theme is CSS served to every browser of the instance. Like the rest of the UI there is no authentication: do not expose AeroFlow to the Internet without an authenticating proxy.

## Statistics

The **Statistiques** tab (`#stats`) shows:

- total space freed, number of conversions, average saving and the biggest single saving;
- a curve of cumulative space saved over time. Conversions made before finish times were recorded (AeroFlow 0.2) have no date and show up as "avant le suivi" (before tracking);
- three before / after donuts: the library by codec before the conversions, the library now, and converted files split into what is left and what was saved;
- the saving of every file, laid out as on disk: library ▸ show ▸ season ▸ episodes, collapsible. A movie alone in its folder (`Heat (1995)/Heat (1995).mkv`) takes a single line. Shows and movies sort by saving, by % or by name; seasons and episodes stay in order. Every folder has an **analyser** (rescan) link.

## Encoders

At startup, AeroFlow test-encodes 8 frames with every encoder. Only those that really work are offered: an encoder listed by ffmpeg can still fail without its GPU or driver.

| Codec | GPU | CPU |
|---|---|---|
| H.265 | `hevc_nvenc`, `hevc_qsv`, `hevc_vaapi` | `libx265` (10-bit) |
| AV1 | `av1_nvenc` (RTX 40+), `av1_qsv` (Arc), `av1_vaapi` | `libsvtav1` (10-bit), `libaom-av1` |
| AV2 | — | detected when present (`libavm`…) |

**Before converting, the UI tells you where the work will run.** Each codec carries a GPU or CPU tag, and a notice names the exact hardware (GPU name read from `nvidia-smi` or `vainfo`). When a codec falls back to the CPU although a GPU is present, the notice explains why. Example: a GTX 1060 encodes H.265 with NVENC but not AV1, which needs an RTX 40 series card, so AV1 runs on the CPU (SVT-AV1), much more slowly. The convert button, the confirmation message and the queue also say GPU or CPU.

Suggested quality values for a visually identical result: **H.265 ≈ 22-24**, **AV1 ≈ 28-32**. Lower means better quality and a bigger file.

> **AV2**: the specification exists, but no stable ffmpeg release ships an AV2 encoder yet. The AV2 option stays greyed out until the container's ffmpeg offers one. If you build ffmpeg with the AVM reference encoder, AeroFlow will detect it.

## Configuration (environment variables)

| Variable | Default | Purpose |
|---|---|---|
| `AEROFLOW_PORT` | `8080` | HTTP port |
| `AEROFLOW_BROWSE_ROOT` | `/data` | the folder browser never goes above this path |
| `AEROFLOW_MEDIA_DIR` | — | optional: creates a first library on a brand-new install |
| `PUID` / `PGID` | `1000` | user and group the process runs as (`0` = root) |
| `UMASK` | `002` | permissions of created files |
| `AEROFLOW_DATA_DIR` | `/config` | SQLite database `aeroflow.db` (libraries, history, cache, themes) |
| `AEROFLOW_WEB_DIR` | `/app/web` | folder holding `index.html` and `themes/` |
| `AEROFLOW_DISABLE_GPU` | `0` | `1` = software encoders only |
| `AEROFLOW_THEME` | `aero` | default theme for browsers that have not picked one (`aero`, `metro`, `vectorgarden`, `orb`, `blood` or `perso-N`) |

## Persistence

Everything is stored in `/config/aeroflow.db`, a real SQLite 3 file written by bsqlite. You can open it with `sqlite3` or DB Browser, preferably while AeroFlow is stopped.

- **`libraries`**: the libraries (name, folder, kind, enabled).
- **`profiles`**: the conversion profiles.
- **`themes`**: custom themes (name, CSS).
- **`jobs`**: the queue and conversion history, with finish time and source codec.
- **`media`**: the result of the last scan, HDR type included. It is the ffprobe cache: after a restart the library shows up immediately, and only new or changed files (size or date) are probed again.

API messages are keys such as `@ack.lib_added|Movies`, which the page translates; job and scan messages work the same way.

Every save rewrites a table inside one transaction (`BEGIN … COMMIT`), so a crash leaves either the old or the new version, never a half-written file. A dedicated thread is the only database writer: HTTP requests, scans and encodes mark the state as changed, and that thread saves it within half a second, even during a long encode.

If the database cannot be read at startup (locked by a backup, a second instance on the same `/config`…), AeroFlow retries for about 15 seconds. If it still fails, it starts without writing to the database for the whole session, so it never overwrites your data with an empty state. The error is shown in the status bar; restart the container once the problem is fixed. Never run two AeroFlow instances on the same `/config`.

A job interrupted by a container stop starts again from the beginning. Temporary `.name.aeroflow-<id>.mkv` files left by a hard stop are deleted on the next scan, unless they belong to a job about to resume. An old `history.json` (AeroFlow 0.1.0) is imported once, then renamed to `history.json.migrated`.

> Like Blood, bsqlite is pre-alpha. It passes the project's ACID suite, but back up `aeroflow.db` if the history matters to you.

## Architecture

```
src/main.blood        startup, configuration, threads, HTTP server (clean stop on SIGTERM)
src/api.blood         REST routes, web page and theme CSS
src/scan.blood        library walking (full or one folder), ffprobe, scanner thread
src/encode.blood      GPU / encoder detection, ffmpeg arguments, encoder thread, progress
src/store.blood       SQLite persistence (bsqlite): libraries, jobs, cache, themes, migrations; writer thread
src/model.blood       shared types and text helpers
docker/entrypoint.sh  PUID / PGID / UMASK and GPU groups
unraid/               Unraid template and icon
.github/workflows/    image build, published to ghcr.io
web/index.html        the page: structure, base style (variables), JavaScript
web/themes/*.css      built-in themes: aero.css, blood.css (Anton + IBM Plex Mono from Google Fonts, Impact / Menlo fallback offline)
```

Four threads share the state: the HTTP server, the scanner, the encoder and the database writer. HTTP requests only read or flag the state; long work runs in the other threads. Jobs run **one at a time**, so a single GPU session is never overloaded.

API:
- info and videos: `GET /api/info`, `GET /api/library`, `GET /api/stats`
- scanning: `POST /api/scan` (optional `{path}` = a single folder)
- libraries: `GET /api/libraries`, `POST /api/libraries` (`{name, path, kind}`), `PUT /api/libraries/{id}` (`{name, kind, enabled}`), `DELETE /api/libraries/{id}`
- folder browser: `POST /api/browse` (`{path}`)
- themes: `GET /theme.css` (this browser's theme), `GET /themes/{id}`, `GET /api/themes`, `GET /api/themes/{id}`, `POST /api/themes` (`{name, css}`), `PUT /api/themes/{id}`, `DELETE /api/themes/{id}`
- profiles: `GET /api/profiles`, `POST /api/profiles`, `PUT /api/profiles/{id}`, `DELETE /api/profiles/{id}`
- conversions: `GET /api/jobs` (queue), `GET /api/history` (every job), `POST /api/jobs` (`{paths, profile, codec, encoder, quality, preset, replace, skip_light, skip_seeding, allow_dv, hwdec}`), `POST /api/jobs/{id}/top`, `POST /api/jobs/cancel_all`, `POST /api/jobs/retry_failed`, `POST /api/jobs/{id}/cancel`, `POST /api/jobs/{id}/retry`, `POST /api/jobs/clear`, `GET /api/jobs/{id}/log`
- health: `GET /healthz`

## Development without Docker

```sh
# Blood compiler: https://github.com/anomalyco/blood/releases (needs clang 16+)
blood check && blood test
blood build aeroflow.main -o aeroflow
AEROFLOW_MEDIA_DIR=~/Videos AEROFLOW_DATA_DIR=./config AEROFLOW_WEB_DIR=./web ./aeroflow
```

Outside Docker the folder browser starts at `/` unless you set `AEROFLOW_BROWSE_ROOT`.

## Good to know

- Blood is **pre-alpha** (first public release on 2026-12-22): its API can change between versions. The version is pinned in the `Dockerfile` (`BLOOD_VERSION`).
- On amd64 the Blood **compiler** needs an AVX2 CPU (Haswell / Zen or newer) to build the image. The resulting binary runs on any x86-64.
- The UI has **no authentication**. Do not expose it to the Internet without an authenticating proxy: it can delete original files.
