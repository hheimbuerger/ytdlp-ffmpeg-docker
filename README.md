# ytdlp-ffmpeg

Lightweight, non-root, container image for yt-dlp command line, including FFmpeg, fetching the latest yt-dlp prerelease at execution time.

## Overview

This image is designed to be run as a command-line tool where any arguments you pass to `docker run` are forwarded directly to yt-dlp. FFmpeg is available for post-processing tasks like format conversion, audio extraction, and video transcoding.
Downloads occur to the volume `/media`, which should be mapped to the desired destination directory on the host.

```
docker run --rm -v $(pwd):/media hheimbuerger/ytdlp-ffmpeg "https://www.youtube.com/watch?v=ft3b1-Cm-0M"
```

## Sources and Dependencies

### Base Image
- **Alpine-based uv image** (`ghcr.io/astral-sh/uv:alpine`) - Provides the uv Python package manager on a minimal Alpine Linux base
- **Why Alpine**: Small footprint (~5MB base), security-focused, and includes essential system tools
- **Why uv**: Modern Python package manager that's faster than pip and handles Python version management

### FFmpeg Binaries  
- **mwader/static-ffmpeg:8.0** - Hardened static PIE binaries from [mwader/static-ffmpeg](https://hub.docker.com/r/mwader/static-ffmpeg/) with no external dependencies
- **Why these binaries**: True static builds that work on any Linux distribution without library conflicts
- **Version**: FFmpeg 8.0 with comprehensive codec support (x264, x265, libass, opus, etc.)

### Python Runtime
- **Python 3.13** - Installed via uv for the latest features and performance improvements
- **Package Management**: yt-dlp installed dynamically via `uvx --prerelease=allow` for always-current versions

## Usage Examples

### Version Information
```bash
# FFmpeg version
✗ docker run --rm -it --entrypoint="" hheimbuerger/ytdlp-ffmpeg ffmpeg -version | grep "ffmpeg version"
ffmpeg version 8.0 Copyright (c) 2000-2025 the FFmpeg developers

# yt-dlp version (downloaded at runtime, so you'll get a different one)
✗ docker run --rm -it hheimbuerger/ytdlp-ffmpeg --version  
Installed 1 package in 79ms
2025.09.19.232813

# Python version
✗ docker run --rm -it --entrypoint="" hheimbuerger/ytdlp-ffmpeg uv run python --version                
Python 3.13.7
```

### Docker Run Examples
```bash
# Download a video to current directory
docker run --rm -v $(pwd):/media hheimbuerger/ytdlp-ffmpeg "https://www.youtube.com/watch?v=ft3b1-Cm-0M"

```bash
# Run as a particular user
docker run --rm --user root -v $(pwd):/media hheimbuerger/ytdlp-ffmpeg "https://www.youtube.com/watch?v=ft3b1-Cm-0M"

# Download with custom format and config directory
docker run --rm \
  -v $(pwd)/downloads:/media \
  -v $(pwd)/config:/config \
  hheimbuerger/ytdlp-ffmpeg \
  --config-location /config/yt-dlp.conf \
  --format "best[height<=720]" \
  "https://example.com/video"
```

### Docker Compose Example
```yaml
version: '3.8'

services:
  yt-dlp:
    image: hheimbuerger/ytdlp-ffmpeg
    volumes:
      - ./downloads:/media
      - ./config:/config
    environment:
      - PUID=1000
      - PGID=1000
    command: >
      --config-location /config/yt-dlp.conf
      --download-archive /config/archive.txt
      --output "/media/%(uploader)s/%(title)s.%(ext)s"
      "https://www.youtube.com/playlist?list=YOUR_PLAYLIST_ID"
```

### Interactive Shell (for debugging)
```bash
# Override entrypoint to get a shell
docker run --rm -it --entrypoint /bin/sh \
  -v $(pwd):/media \
  hheimbuerger/ytdlp-ffmpeg
```