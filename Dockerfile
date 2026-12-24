# syntax=docker/dockerfile:1.7
# AeroFlow — Blood server + ffmpeg (CPU, NVIDIA NVENC, Intel QSV, VA-API)

############################ build ############################
FROM ubuntu:24.04 AS build
ARG BLOOD_VERSION=0.0.22
ARG TARGETARCH
# The Blood compiler itself needs an x86-64-v3 (AVX2) CPU on amd64; the
# program it emits is built for any x86-64 with BLOOD_CPU=generic.
ENV BLOOD_CC=clang BLOOD_CPU=generic DEBIAN_FRONTEND=noninteractive
RUN apt-get update && apt-get install -y --no-install-recommends \
        ca-certificates curl clang git \
    && rm -rf /var/lib/apt/lists/*
RUN set -eu; \
    case "$TARGETARCH" in \
      amd64) asset="linux-x86_64" ;; \
      arm64) asset="linux-arm64" ;; \
      *) echo "architecture non supportée par Blood : $TARGETARCH" >&2; exit 1 ;; \
    esac; \
    base="https://github.com/anomalyco/blood/releases/download/v${BLOOD_VERSION}"; \
    file="blood-${BLOOD_VERSION}-${asset}.tar.gz"; \
    cd /tmp && curl -fsSLO "$base/$file" && curl -fsSLO "$base/SHA256SUMS.txt"; \
    grep " $file\$" SHA256SUMS.txt | sha256sum -c -; \
    mkdir -p /opt/blood && tar xzf "$file" -C /opt/blood && rm -f "$file"; \
    /opt/blood/blood --version
ENV PATH="/opt/blood:${PATH}"
WORKDIR /src
COPY package.blood package.lock ./
RUN blood pkg fetch
COPY src ./src
RUN blood test && blood build aeroflow.main -o /out/aeroflow

############################ runtime ############################
FROM ubuntu:24.04
ARG TARGETARCH
ENV DEBIAN_FRONTEND=noninteractive
# ffmpeg 6.1 (libx265, SVT-AV1, libaom, NVENC, QSV via oneVPL, VA-API) +
# VA-API drivers for Intel (iHD) and AMD (Mesa radeonsi).
RUN sed -i 's/^Components: main restricted$/Components: main restricted universe multiverse/' /etc/apt/sources.list.d/ubuntu.sources \
    && apt-get update && apt-get install -y --no-install-recommends \
        ffmpeg ca-certificates curl tini mesa-va-drivers vainfo \
    && if [ "$TARGETARCH" = "amd64" ]; then \
         apt-get install -y --no-install-recommends intel-media-va-driver-non-free libvpl2 libmfx-gen1.2 || true; \
       fi \
    && rm -rf /var/lib/apt/lists/*
COPY --from=build /out/aeroflow /app/aeroflow
COPY web /app/web
COPY docker/entrypoint.sh /app/entrypoint.sh
ENV AEROFLOW_PORT=8080 \
    AEROFLOW_BROWSE_ROOT=/data \
    AEROFLOW_DATA_DIR=/config \
    PUID=1000 PGID=1000 UMASK=002 \
    AEROFLOW_WEB_DIR=/app/web \
    NVIDIA_VISIBLE_DEVICES=all \
    NVIDIA_DRIVER_CAPABILITIES=compute,video,utility
VOLUME ["/data", "/config"]
EXPOSE 8080
HEALTHCHECK --interval=30s --timeout=5s --start-period=20s \
    CMD curl -fsS "http://127.0.0.1:${AEROFLOW_PORT}/healthz" || exit 1
ENTRYPOINT ["/usr/bin/tini", "--", "/app/entrypoint.sh"]
CMD ["/app/aeroflow"]
