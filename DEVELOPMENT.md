# Development

### Build & inspect

```
$ docker build --no-cache -t hheimbuerger/ytdlp-ffmpeg . && docker run --rm -it --entrypoint /bin/sh hheimbuerger/ytdlp-ffmpeg
```

### Test

```
$ docker build --no-cache -t hheimbuerger/ytdlp-ffmpeg . && docker run --rm hheimbuerger/ytdlp-ffmpeg https://www.youtube.com/watch?v=jNQXAC9IVRw
```
