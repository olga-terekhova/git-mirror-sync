FROM debian:stable-slim

RUN apt-get update && apt-get install -y \
    git \
    python3 \
    python3-pip \
    && pip3 install git-filter-repo --break-system-packages \
    && rm -rf /var/lib/apt/lists/*

WORKDIR /workspace

ENTRYPOINT ["bash", "sync-mirror.sh"]