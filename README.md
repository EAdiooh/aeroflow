# AeroFlow 🫧

A small home-grown "FileFlows": AeroFlow walks your video library (movies, TV shows…), shows the size, codec, resolution and bitrate of every file, estimates how much space you could save, then re-encodes with **ffmpeg** to **H.265**, **AV1** or **AV2** (when your ffmpeg can). When a GPU is passed into the container, it is used.

- Server written in **[Blood](https://github.com/anomalyco/blood)** (v0.0.22): `src/*.blood`
- **SQLite** database through **bsqlite**, the SQLite 3 engine written entirely in Blood (`pkg/bsqlite` in the Blood repository)
- One framework-free web page (`web/index.html`) dressed by interchangeable **CSS themes** (see [Themes](#themes)). The UI text is in French.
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

## In an *arr stack

- **Same mount as Sonarr / Radarr.** Mount the same root (`/data` in the TRaSH guides) at the same place, so paths are identical in every container.
- **Libraries are managed from the UI.** Nothing to declare in the environment: add, rename, disable or remove libraries from the web interface, with a folder browser (for example `/data/media/movies` as movies, `/data/media/tv` as TV shows). They are stored in the database. Two libraries cannot overlap, and removing a library never deletes a file.
- **`PUID` / `PGID` / `UMASK`**, like linuxserver.io images. Use the same values as your other containers: converted files then belong to the same user, so Sonarr / Radarr can still rename or replace them. GPU access (`/dev/dri`) is kept automatically.
- **Mind the replace option.** With "Remplacer l'original" (replace original), `movie.mp4` becomes `movie.mkv`. Run a "Rescan" in Sonarr / Radarr afterwards so they pick up the new file.

## Usage

1. Add your libraries (**+ Ajouter**). Each new library is scanned right away; files that are already known and unchanged are not probed again.
   - **Analyser** on a library, or **Analyser ce dossier** in the folder browser, rescans only that folder (for example a show after a new episode).
   - **Relancer l'analyse** rescans every enabled library.
2. The **À optimiser** (to optimise) filter lists videos in H.264, MPEG-4, MPEG-2, VC-1 and so on. Sort by size and tick what you want to convert.
3. Pick the codec, the encoder (**Automatique** takes the first one that works, GPU first), the quality and the speed, then **Convertir**.
4. The queue shows progress, speed, time left and the final saving. You can cancel or retry a job.

While encoding, ffmpeg writes to a hidden file (`.name.aeroflow-<id>.mkv`) next to the source. Then:

- if the result is **not smaller**, it is deleted and the original is kept (the job is marked "Ignoré", skipped);
- otherwise, with **replace original**, the source is deleted and replaced by `name.mkv`;
- without that option, a copy `name.x265.mkv` or `name.av1.mkv` is written next to it.

Every audio, subtitle and attachment track is copied as is. Only the video is re-encoded, into MKV.

## Themes

A theme is **one CSS file** loaded after the page's base style. The **🎨 Thème** button lists the available themes and switches instantly. The choice is remembered per browser (`aeroflow_theme` cookie).

Built-in themes (`web/themes/`):
- **Frutiger Aero** (`aero.css`): sky, grass, bubbles, frosted glass, glossy "aqua" buttons.
- **Blood** (`blood.css`): the art direction of [blood-lang.org](https://blood-lang.org). Black ground, red ink `#dc1f3a`, Anton wordmark, monospace text, stamped markers, hatched bars, section titles in a left column.

**Making your own theme**: *🎨 Thème ▸ Gérer les thèmes…*
- **+ Nouveau thème** starts from a template that only redefines the base style's variables (`--bg`, `--fg`, `--accent`, `--card-bg`, `--radius`, `--font`, chart colours `--pie-*`…). About fifteen lines make a complete theme.
- **Dupliquer** (duplicate) Aero or Blood to restyle everything: layout, decoration, fonts.
- **Import a .css** file, or **download** a theme to share it.
- **Live preview** applies the CSS to the page as you type. Custom themes are stored in the SQLite database. Built-in themes cannot be edited: duplicate them instead.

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
| `AEROFLOW_THEME` | `aero` | default theme for browsers that have not picked one (`aero`, `blood` or `perso-N`) |

## Persistence

Everything is stored in `/config/aeroflow.db`, a real SQLite 3 file written by bsqlite. You can open it with `sqlite3` or DB Browser, preferably while AeroFlow is stopped.

- **`libraries`**: the libraries (name, folder, kind, enabled).
- **`themes`**: custom themes (name, CSS).
- **`jobs`**: the queue and conversion history, with finish time and source codec.
- **`media`**: the result of the last scan. It is the ffprobe cache: after a restart the library shows up immediately, and only new or changed files (size or date) are probed again.

Every save rewrites a table inside one transaction (`BEGIN … COMMIT`), so a crash leaves either the old or the new version, never a half-written file. A dedicated thread is the only database writer: HTTP requests, scans and encodes mark the state as changed, and that thread saves it within half a second, even during a long encode.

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
- conversions: `GET /api/jobs`, `POST /api/jobs` (`{paths, codec, encoder, quality, preset, replace}`), `POST /api/jobs/{id}/cancel`, `POST /api/jobs/{id}/retry`, `POST /api/jobs/clear`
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
