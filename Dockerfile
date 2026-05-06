# Use Alpine-based uv image
FROM ghcr.io/astral-sh/uv:alpine

# Copy static ffmpeg binaries (no external dependencies)
COPY --from=mwader/static-ffmpeg:8.1.1 /ffmpeg /usr/local/bin/ffmpeg
COPY --from=mwader/static-ffmpeg:8.1.1 /ffprobe /usr/local/bin/ffprobe

# Install Deno binary from edge (not in stable); coreutils from stable only to
# avoid musl symbol mismatches (edge coreutils uses renameat2 which stable musl
# doesn't export, but ffmpeg needs).
RUN apk add --no-cache \
    --repository=https://dl-cdn.alpinelinux.org/alpine/edge/main \
    --repository=https://dl-cdn.alpinelinux.org/alpine/edge/community \
    deno && \
    apk add --no-cache coreutils
# also installs coreutils, because that silences the `realpath: --: No such file or directory` warning of uvx running in Alpine (busybox doesn't support that parameter)

# Set environment variables
ENV PYTHONUNBUFFERED=1 \
    PYTHONDONTWRITEBYTECODE=1 \
    UV_PYTHON_INSTALL_DIR=/tmp/uv-python \
    UV_CACHE_DIR=/tmp/uv-cache \
    UV_TOOL_DIR=/tmp/uv-tools \
    DENO_DIR=/tmp/deno-cache

# PYTHONUNBUFFERED=1: Makes Python output appear immediately in docker logs
# PYTHONDONTWRITEBYTECODE=1: Prevents .pyc files to keep image cleaner
# UV_PYTHON_INSTALL_DIR: Store Python runtime in writable location for any user
# UV_CACHE_DIR: Store uv cache in writable location for any user
# UV_TOOL_DIR: Store uvx tools in writable location for any user
# DENO_DIR: Store Deno cache in writable location for any user

# Create directories for host mounts and UV cache
#RUN mkdir -p /config /media /tmp/uv-python /tmp/uv-cache /tmp/uv-tools /tmp/deno-cache && \
#    chmod 777               /tmp/uv-python /tmp/uv-cache /tmp/uv-tools /tmp/deno-cache
RUN mkdir -p /config /media && \
    chmod 777 /config /media

# Install Python using uv
RUN uv python install 3.13.13 && \
    rm -rf /tmp/uv-cache

# Create a non-root user for security and proper file permissions
RUN adduser -D -s /bin/sh app
USER app

# Declare volumes for /config and /media
VOLUME ["/config", "/media"]

# Set the working directory to /media (where downloads will go)
WORKDIR /media

# Set up entrypoint to run yt-dlp via uvx
ENTRYPOINT ["uvx", "--prerelease=allow", "yt-dlp[default]"]

# Default arguments (can be overridden)
CMD ["--help"]
