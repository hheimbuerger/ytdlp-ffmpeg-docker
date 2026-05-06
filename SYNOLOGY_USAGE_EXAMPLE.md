# Full Usage Example: Syncing playlists onto Android tablets via Synology NAS

**Use Case**: Using the Scheduled Tasks feature of Synology DSM to download the latest videos from certain playlists nightly, and then having them synced to mobile devices.

**Setup Instructions**:

1. Create a media folder on a volume, I'll assume `/volume1/media/news`.

2. Create a dedicated DSM user to run the downloader. This user will both execute the scheduled script and be the identity the container runs as — so all downloaded files will be owned by it, and the post-download `touch` will work without needing root.

   In **Control Panel > User & Group > User**, click **Create** and set up a user, e.g. `ytdlp-downloader`:
   - Set a password (won't be used interactively, but DSM requires one)
   - In **Assign Shared Folder Permissions**: grant Read/Write on the media folder from step 1; deny all others
   - In **Assign Application Permissions**: deny all

   Then add the user to the `docker` group so it can run `docker` commands without root. In **Control Panel > User & Group > Group**, edit the `docker` group and add `ytdlp-downloader`.

   Optionally, also create a separate group (e.g. `media-sync`) and add `ytdlp-downloader` to it. This is useful if you want your own personal DSM account to also have access to the downloaded files.

   Once created, SSH into the NAS and run:
   ```sh
   id ytdlp-downloader
   # e.g.: uid=1026(ytdlp-downloader) gid=100(users) groups=100(users),999(docker),65100(media-sync)
   ```
   Note the UID and the GID of the group you want Docker to use — you'll need these for the run script in step 5.

3. Create a project folder for managing configuration and state, I'll assume `/volume1/docker/ytdlp-news-downloader`, and a `config` subdirectory inside it. The `config` folder will be mapped into the Docker container as `/config` and will also store yt-dlp's archive file, which holds a list of video IDs that have previously been downloaded.

4. Create a new configuration file for yt-dlp in the project's config folder: `/volume1/docker/ytdlp-news-downloader/config/ytdlp.yaml`, e.g.:

```yaml
# channels to archive
"ytuser:tagesschau"                                                   # ARD Tagesschau
"ytuser:@weltspiegel"                                                  # ARD Weltspiegel
"https://www.youtube.com/playlist?list=PLdPrKDvwrog5pMbxPzu-607xvSOoRmNLR"  # ZDF Auslandsjournal

# which videos to download
--download-archive /config/news.archive                      # read and update the list of video IDs already downloaded across runs, persistent storage
--match-filter "!is_live & !was_live & title !~ (?i)Podcast"  # skip currently-live streams, VOD replays of streams, and podcasts
--break-on-existing                                          # we'll go reverse chronological through each playlist, until we reach an already downloaded item
--break-per-input                                            # apply break-on-existing per channel/playlist

# define the filename structure (e.g. group by channel, then order chronologically when shown alphabetically)
--output "%(uploader)s %(upload_date>%Y-%m-%d)s - %(title)s.%(ext)s"

# choose which quality to download
--format "best[height<=1080]/bestvideo[height<=1080][fps<=30]+bestaudio/bestvideo[height<=1080]+bestaudio/best"

# embeds
--embed-metadata
--embed-subs
--sub-langs "en.*,de.*,fr.*,sq.*,*.live_chat"

# Synology-specific
--no-mtime     # we don't want the real mtime, because we're using the mtime (time of download) as an indicator what to 'touch'
               # outside of the Docker container, which is necessary to make Synology Cloud Sync detect and queue it up for synchronization!
--no-progress  # the script will run headless, so we're only interested in outcomes
--no-colors    # turn off colored output, it doesn't render well in the logs

# temp files (partial downloads, pre-merge streams) -- keep these inside the container, not in /media
--paths temp:/tmp/ytdlp-temp

# cache (YouTube player JS, client signatures) -- disable entirely; the container is ephemeral so
# any cache built during a run would be thrown away anyway
--no-cache-dir
```

5. We'll also create a helper script to run the container. It's easier to manage than having to work in that little command box that the DSM UI provides: `/volume1/docker/ytdlp-news-downloader/run_docker_as_scheduled_task.sh`

```sh
#!/bin/sh

CONTAINER_UID=1100   # UID the container runs as -- files on the host will be owned by this user
CONTAINER_GID=65100  # GID the container runs as -- must be numeric: Docker resolves names against the container's /etc/passwd, not the NAS
CONFIG_PATH=/volume1/docker/ytdlp-news-downloader/config
MEDIA_PATH=/volume1/media/news

now=`date` && echo "Docker run started at $now"
if docker run --name ytdlp-news-downloader \
               --rm \
               --user $CONTAINER_UID:$CONTAINER_GID \
               --network bridge \
               --volume $CONFIG_PATH:/config \
               --volume $MEDIA_PATH:/media \
               hheimbuerger/ytdlp-ffmpeg \
               --config-location /config/ytdlp.yaml; then
    now=`date` && echo "Docker run completed at $now"
    find $MEDIA_PATH -mtime -1 -exec touch {} \;
    now=`date` && echo "Touched new files at $now"
else
    now=`date` && echo "Docker run failed at $now with exit code $?"
fi
```

This touches on a real oddity of DSM. Synology Cloud Sync will not detect changes in files created by a Docker container through a host volume — confirmed still the case on DSM 7.x.

What this script does is `touch` all the newly downloaded files from outside the Docker container once it finishes. That is enough to make Cloud Sync notice and upload them.

You could now open an SSH connection to your Synology and test this by executing the newly created script as `ytdlp-downloader` (because we'll set up the Task Scheduler to run it as that user as well):

```sh
sudo -u ytdlp-downloader /bin/sh /volume1/docker/ytdlp-news-downloader/run_docker_as_scheduled_task.sh
```

6. Next, we need to run that script via the DSM Task Scheduler. I'm assuming DSM 7.2 here. Open the `Control Panel > Task Scheduler`, then click on `Create > Scheduled Task > User-defined script`:

    **Task**: `Nightly news sync`, or any other name of your choosing
    **User**: `ytdlp-downloader` (the user created in step 2, which is in the `docker` group)
    **Schedule**: e.g. set to `Repeat: Daily` and `Start Time: 03:00`.
    **Send run details by email**: `yes`, if you want to monitor this closely for failures in the beginning
    **User-defined script**: `/bin/sh /volume1/docker/ytdlp-news-downloader/run_docker_as_scheduled_task.sh`

7. To get this onto your mobile devices, in DSM open `Cloud Sync` and create or reuse a connection with your favorite cloud storage provider (most have a 100 GB plan for ~2€/month, which I find sufficient for this). I recommend setting the **Sync direction** to `Bidirectional`. This allows you to simply delete watched videos from the mobile devices, which is very natural cleanup.
You could probably also do this with Synology Drive or SMB or WebDAV, but Cloud Sync works particularly well here because it pairs naturally with the next step.

8. On Android tablets/phones, I highly recommend the amazing [MetaCtrl apps, like AutoSync/DropSync/OneSync](https://metactrl.com/), which sync all the videos to your mobile devices in the background.

Finally: the videos just appear in your favorite media player automatically — this entire flow is now fully automated! Just delete the ones you watched or don't care about, and you'll make space for more.
