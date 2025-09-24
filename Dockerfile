# Use Alpine-based uv image
FROM ghcr.io/astral-sh/uv:alpine

# Copy static ffmpeg binaries (no external dependencies)
COPY --from=mwader/static-ffmpeg:8.0 /ffmpeg /usr/local/bin/ffmpeg
COPY --from=mwader/static-ffmpeg:8.0 /ffprobe /usr/local/bin/ffprobe

# Set environment variables
ENV PYTHONUNBUFFERED=1 \      
    PYTHONDONTWRITEBYTECODE=1 \
    UV_PYTHON_INSTALL_DIR=/tmp/uv-python \
    UV_CACHE_DIR=/tmp/uv-cache \
    UV_TOOL_DIR=/tmp/uv-tools
# PYTHONUNBUFFERED=1: Makes Python output appear immediately in docker logs
# PYTHONDONTWRITEBYTECODE=1: Prevents .pyc files to keep image cleaner
# UV_PYTHON_INSTALL_DIR: Store Python runtime in writable location for any user
# UV_CACHE_DIR: Store uv cache in writable location for any user
# UV_TOOL_DIR: Store uvx tools in writable location for any user

# Create directories for host mounts and UV cache
RUN mkdir -p /config /media /tmp/uv-python /tmp/uv-cache /tmp/uv-tools && \
    chmod 777               /tmp/uv-python /tmp/uv-cache /tmp/uv-tools

# Install Python using uv
RUN uv python install 3.13.7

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