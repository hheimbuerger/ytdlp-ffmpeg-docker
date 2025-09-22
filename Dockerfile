# Use Alpine-based uv image
FROM ghcr.io/astral-sh/uv:alpine

# Copy static ffmpeg binaries (no external dependencies)
COPY --from=mwader/static-ffmpeg:8.0 /ffmpeg /usr/local/bin/ffmpeg
COPY --from=mwader/static-ffmpeg:8.0 /ffprobe /usr/local/bin/ffprobe

# Set environment variables
ENV PYTHONUNBUFFERED=1 \      
    PYTHONDONTWRITEBYTECODE=1 \
    UV_CACHE_DIR=/tmp/uv-cache
# PYTHONUNBUFFERED=1: Makes Python output appear immediately in docker logs
# PYTHONDONTWRITEBYTECODE=1: Prevents .pyc files to keep image cleaner
# UV_CACHE_DIR: tells uv where to store its files, so it doesn't pick a directory it doesn't have permissions to, e.g. /.cache/uv

# Install Python using uv
RUN uv python install 3.13

# Create directories for host mounts
RUN mkdir -p /config /media

# Create a non-root user for security and proper file permissions
RUN adduser -D -s /bin/sh app
USER app

# Declare volumes for /config and /media
VOLUME ["/config", "/media"]

# Set the working directory to /media (where downloads will go)
WORKDIR /media

# Set up entrypoint to run yt-dlp via uvx
ENTRYPOINT ["uvx", "--prerelease=allow", "yt-dlp"]

# Default arguments (can be overridden)
CMD ["--help"]