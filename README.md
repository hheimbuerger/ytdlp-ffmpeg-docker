# ytdlp-ffmpeg

Lightweight, non-root, container image for yt-dlp command line, including FFmpeg and Deno, fetching the latest yt-dlp prerelease at execution time.

## Overview

This image is designed to be run as a command-line tool where any arguments you pass to `docker run` are forwarded directly to yt-dlp. FFmpeg is available for post-processing tasks like format conversion, audio extraction, and video transcoding.
Downloads occur to the volume `/media`, which should be mapped to the desired destination directory on the host.

```
docker run --rm --volume=$(pwd):/media hheimbuerger/ytdlp-ffmpeg "https://www.youtube.com/watch?v=ft3b1-Cm-0M"
```

## Sources and Dependencies

### Alpine & uv (Base Image)
- **Alpine-based uv image**: `ghcr.io/astral-sh/uv:alpine` — Provides the uv Python package manager on a minimal Alpine Linux base
- **Why Alpine**: Small footprint (~5MB base), security-focused, and includes essential system tools
- **Why uv**: Modern Python package manager that handles Python Runtime management

### FFmpeg
- **Version**: FFmpeg 8.1 with comprehensive codec support (x264, x265, libass, opus, etc.)
- **Source**: `mwader/static-ffmpeg:8.1` — Hardened static PIE binaries from [mwader/static-ffmpeg](https://hub.docker.com/r/mwader/static-ffmpeg/) with no external dependencies, copied over at image build time

### Python Runtime
- **Version**: Python 3.13.12
- **Source**: Installed via uv at image build time

### yt-dlp
- **Version**: *latest*, at container execution time!
- **Source**: Installed dynamically at container execution time via `uvx --prerelease=allow`
- **Why this approach**: yt-dlp is changing daily and often needs to adapt to its sources, so this reduces the need to constantly rebuild the Docker image

### External JS Scripts
- **JS Runtime**: Includes Deno 2.7+
- **EJS Challenge Solver Scripts**: Installed dynamically at container execution time alongside yt-dlp (using the `[default]` dependency group)


## Docker Run Examples
```bash
# Run as a particular user
docker run --rm --user guest --volume $(pwd):/media hheimbuerger/ytdlp-ffmpeg "https://www.youtube.com/watch?v=ft3b1-Cm-0M"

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
    environment:
      - PUID=1000
      - PGID=1000
    command: >
      --config-location /config/yt-dlp.conf
      --download-archive /config/archive.txt
      --output "/media/%(uploader)s/%(title)s.%(ext)s"
      "https://www.youtube.com/playlist?list=YOUR_PLAYLIST_ID"
```


## Full Usage Example: Syncing playlists onto Android tablets via Synology NAS

**Use Case**: Using the Scheduled Tasks feature of Synology DSM to download the latest videos from certain playlists nightly, and then having them synced to mobile devices.

**Setup Instructions**:

TODO: create a user account for this

1. Create a media folder on a volume, I'll assume /volume1/media/news.

2. Create a project folder for managing configuration and state, I'll assume `/volume1/docker/ytdlp-news-downloader`.

3. Create a `config` subdirectory therein -- this will get mapped into the Docker container as `/config`. It will also store yt-dlp's archive file, which holds a list of video IDs that have previously been downloaded.

4. Create a new configuration file for yt-dlp in the project's config folder: `/volume1/docker/ytdlp-news-downloader/config/news.ytdlpconfig`, e.g.:

```yaml
# channels to archive
"ytuser:tagesschau"                                                         # ARD Tagesschau
"https://www.youtube.com/@weltspiegel"                                      # ARD Weltspiegel
"https://www.youtube.com/playlist?list=PLdPrKDvwrog5pMbxPzu-607xvSOoRmNLR"  # ZDF Auslandsjournal

# which videos to download
--download-archive /config/news.archive                      # read and update the list of video IDs already downloaded across runs, persistent storage
--match-filter "is_live & !was_live & title !~ (?i)Podcast"  # ignore live streams, VODs and podcasts
--break-on-existing                                          # we'll go reverse chronological through each playlist, until we reach an already downloaded item
--break-per-input                                            # apply break-on-existing per channel/playlist

# define the filename structure (e.g. group by channel, then order chronologically when shown alphabetically)
--output "%(uploader)s %(upload_date>%Y-%m-%d)s - %(title)s.%(ext)s"

# choose which quality to download
--format "best[height<=1080]/bestvideo[height<=1080][fps<=30]+bestaudio/bestvideo[height<=1080]+bestaudio/best"

# embeds
--embed-metadata
--embed-subs
--sub-langs "en.*,de.*,fr.*,al.*,*.live_chat"  # adjust to languages you understand

# Synology-specific
--no-mtime     # we don't want the real mtime, because we're using the mtime (time of download) as an indicator what to 'touch'
               # outside of the Docker container, which is necessary to make Synology Cloud Sync detect and queue it up for synchronization!
--no-progress  # the script will run headless, so we're only interested in outcomes
--no-colors    # turn off colored output, it doesn't render well in the logs

# system config
--cache-dir /tmp/ffmpeg_cache
```

5. We'll also create a helper script to run the container. It's easier to manage than having to work in that little command box that DSM provides: `/volume1/docker/ytdlp-news-downloader/run_docker_as_scheduled_task.sh`

```sh
#!/bin/sh

USER=1100     # insert your user ID here!
GROUP=65100   # insert your group ID here!
CONFIG_PATH=/volume1/docker/ytdlp-news-downloader/config
MEDIA_PATH=/volume1/media/news

now=`date` && echo "Docker run started at $now"
if docker run --name ytdlp-news-downloader \
               --rm \
               --user $USER:$GROUP \
               --network bridge \
               --volume $CONFIG_PATH:/config \
               --volume $MEDIA_PATH:/media \
               hheimbuerger/ytdlp-ffmpeg \
               --config-location /config/news.ytdlpconfig; then
    now=`date` && echo "Docker run completed at $now"
    find $MEDIA_PATH -mtime -1 -exec touch {} \;
    now=`date` && echo "Touched new files at $now"
else
    now=`date` && echo "Docker run failed at $now with exit code $?"
fi
```

This touches on a real oddity of DSM. Synology Cloud Sync will not detect changes in files created by a Docker container through a host volume!
Sounds crazy? I agree!
I had this (kinda) confirmed as "by design" from Synology support for an earlier DSM version (6.x?). I think it's still the case, but please prove me wrong or show me a better workaround!

What this script is doing is `touch`ing all the files once again from outside the Docker container when that has finished, which
then helps making Synology Cloud Sync pick this.

You could now open an SSH connection to your Synology and test this by simply exucuting the newly created script with `sudo` (because we'll set up the Task Scheduler to run this as root as well).

6. Next, we need to run that script via the DSM Task Scheduler. I'm assuming DSM 7.2 here. Open the `Control Panel > Task Scheduler`, then click on `Create > Scheduled Task > User-defined script`:

    **Task**: `Nightly news sync`, or any other name of your choosing  
    **User**: `root`, I believe this requires to be run as root to allow `docker run`, but would be nice if someone found a way to run it as the `docker` user.  
    **Schedule**: e.g. set to `Repeat: Daily` and `Start Time: 03:00`.  
    **Send run details by email**: `yes`, if you want to monitor this closely for failures in the beginning  
    **User-defined script**: `/bin/sh /volume1/docker/ytdlp-news-downloader/run_docker_as_scheduled_task.sh`  

7. To get this onto your mobile devices, in DSM open `Cloud Sync` and create or reuse a connection with your favorite cloud storage provider (most have a 100 GB plan for ~2€/month, which I find sufficient for this). I recommend setting the **Sync direction** to `Bidirectional`. This allows you to simply delete watched videos from the mobile devices, which is the natural purging.
You could probably also do this with Synology Drive or SMB or WebDAV, but this works well because of the following:

8. On Android tablets/phones, I highly recommend the amazing [MetaCtrl apps, like AutoSync/DropSync/OneSync](https://metactrl.com/), which sync all the videos to your mobile devices in the background.

Finally: the videos just appear in your favorite editor automatically — this entire flow is now fully automated!

## Troubleshooting and Development

### Version Information
```bash
# FFmpeg version
✗ docker run --rm -it --entrypoint="" hheimbuerger/ytdlp-ffmpeg ffmpeg -version | grep "ffmpeg version"
ffmpeg version 8.1 Copyright (c) 2000-2026 the FFmpeg developers

# yt-dlp version (downloaded at runtime, so you'll get a different one)
✗ docker run --rm -it hheimbuerger/ytdlp-ffmpeg --version  
Installed 11 packages in 50ms
2026.03.29.233709

# Python version
✗ docker run --rm -it --entrypoint="" hheimbuerger/ytdlp-ffmpeg uv run python --version                
Python 3.13.12
```

### Interactive Shell (for debugging)
```bash
# Override entrypoint to get a shell
docker run --rm -it --entrypoint /bin/sh \
  -v $(pwd):/media \
  hheimbuerger/ytdlp-ffmpeg
```