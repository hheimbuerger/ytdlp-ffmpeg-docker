# ytdlp-ffmpeg

Lightweight, non-root Docker image for the **yt-dlp** CLI, including FFmpeg and Deno, fetching the latest yt-dlp prerelease at execution time.

## Overview

This image is designed to be run as a command-line tool where any arguments you pass to `docker run` are forwarded directly to yt-dlp. FFmpeg is available for post-processing tasks like format conversion, audio extraction, and video transcoding.
Downloads are written to the volume `/media`, which should be mapped to the desired destination directory on the host, e.g. the current working directory.

```bash
docker run --rm \
           --volume=$(pwd):/media \
           hheimbuerger/ytdlp-ffmpeg \
           "https://www.youtube.com/watch?v=ft3b1-Cm-0M"
```


## Docker Run Examples
```bash
# Run as a particular user
docker run --rm --user $(id -u):$(id -g) --volume $(pwd):/media hheimbuerger/ytdlp-ffmpeg "https://www.youtube.com/watch?v=ft3b1-Cm-0M"

# Download with custom format and config directory
docker run --rm \
  -v $(pwd)/config:/config \
  -v $(pwd)/downloads:/media \
  hheimbuerger/ytdlp-ffmpeg \
  --config-location /config/yt-dlp.conf \
  --format "best[height<=720]" \
  "https://example.com/video"
```


## Docker Compose Example
```yaml
services:
  yt-dlp:
    image: hheimbuerger/ytdlp-ffmpeg
    volumes:
      - ./downloads:/media
      - ./config:/config
    user: "1000:65000"
    command: >
      --config-location /config/yt-dlp.conf
      --download-archive /config/archive.lst
      --output "/media/%(uploader)s/%(title)s.%(ext)s"
      "https://www.youtube.com/playlist?list=YOUR_PLAYLIST_ID"
```


## Full Usage Example: Syncing playlists onto Android tablets via Synology NAS

See [SYNOLOGY_USAGE_EXAMPLE.md](SYNOLOGY_USAGE_EXAMPLE.md) for a complete walkthrough of using this image with Synology DSM scheduled tasks and Cloud Sync to automatically download playlists nightly and sync them to mobile devices.


## Sources and Dependencies

### yt-dlp
- **Version**: *latest prerelease*, fetched at container startup
- **Source**: Installed dynamically at container execution time via `uvx --prerelease=allow`
- **Why this approach**: yt-dlp is changing frequently to keep up with changes on its supported platforms, so this reduces the need to constantly rebuild the Docker image

### Alpine & uv (Base Image)
- **Alpine-based uv image**: `ghcr.io/astral-sh/uv:alpine` — Provides the uv Python package manager on a minimal Alpine Linux base
- **Why Alpine**: Small footprint (~5MB base), security-focused, and includes essential system tools
- **Why uv**: Modern Python package manager that handles Python runtime management

### Python Runtime
- **Version**: Python 3.13.13
- **Source**: Installed via uv at image build time

### FFmpeg
- **Version**: FFmpeg 8.1.1 with comprehensive codec support (x264, x265, libass, opus, etc.)
- **Source**: `mwader/static-ffmpeg:8.1.1` — Hardened static PIE binaries from [mwader/static-ffmpeg](https://hub.docker.com/r/mwader/static-ffmpeg/) with no external dependencies, copied over at image build time

### External JS Scripts
- **JS Runtime**: Includes Deno 2.7+
- **JavaScript challenge solver scripts**: Installed as part of `yt-dlp[default]` at container execution time


## Volumes

The image defines two mount points:

| Volume | Purpose | Required |
|--------|---------|----------|
| `/media` | Download destination — all yt-dlp output goes here | Yes |
| `/config` | Persistent configuration and state (yt-dlp config files, download archive) | No |

### `/media`

The working directory inside the container. Map it to the host directory where you want files to land.

```bash
-v /path/to/downloads:/media
```

### `/config`

Optional but recommended for recurring use. Store your `yt-dlp.conf` here and pass it with `--config-location /config/yt-dlp.conf`. Also the natural home for a [download archive](https://github.com/yt-dlp/yt-dlp#download-options) (`--download-archive /config/archive.lst`) so yt-dlp remembers what it already fetched across container runs.

```bash
-v /path/to/config:/config
```

### File ownership

The container runs as a non-root user (`app`). To ensure downloaded files are owned by your host user, pass `--user $(id -u):$(id -g)`.

```bash
docker run --rm \
  --user $(id -u):$(id -g) \
  -v $(pwd):/media \
  hheimbuerger/ytdlp-ffmpeg \
  "https://www.youtube.com/watch?v=..."
```


## Development and Troubleshooting

### Version Information

```bash
# FFmpeg version
$ docker run --rm -it --entrypoint="" hheimbuerger/ytdlp-ffmpeg ffmpeg -version | grep "ffmpeg version"
ffmpeg version 8.1.1 Copyright (c) 2000-2026 the FFmpeg developers

# yt-dlp version (downloaded at runtime, so you'll get a different one)
$ docker run --rm -it hheimbuerger/ytdlp-ffmpeg --version
Installed 11 packages in 50ms
2026.05.03.233852

# Python version
$ docker run --rm -it --entrypoint="" hheimbuerger/ytdlp-ffmpeg uv run python --version
Python 3.13.13
```

### Local testing

```bash
# Build into a local tag
$ docker build --pull -t ytdlp-ffmpeg .

# Test run
$ docker run --rm -v "$(pwd):/media" ytdlp-ffmpeg "https://youtube.com/VIDEO_ID"

# Inspect with a shell (for debugging)
$ docker run --rm -it --entrypoint /bin/sh \
  -v $(pwd):/media \
  ytdlp-ffmpeg
```

### Releasing

To build and push a new image with the latest base image and packages:

```bash
# Build with --pull to ensure the latest uv:alpine base image is used
docker build --pull -t hheimbuerger/ytdlp-ffmpeg .

# Push to Docker Hub
docker push hheimbuerger/ytdlp-ffmpeg
```

`--pull` forces Docker to re-fetch `ghcr.io/astral-sh/uv:alpine` even if a cached version exists locally, picking up any Alpine or uv updates. The `apk add` packages (deno, coreutils) and the Python runtime are always fetched fresh at build time regardless.
