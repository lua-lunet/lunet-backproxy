FROM debian:trixie-slim

RUN apt-get update && apt-get install -y --no-install-recommends \
    bash \
    ca-certificates \
    coreutils \
    curl \
    git \
    jq \
    libsodium23 \
    libuv1 \
    sqlite3 \
    luajit \
    && ln -s libsodium.so.23 "$(dirname "$(ldconfig -p | awk '/libsodium\.so\.23/{print $NF; exit}')")/libsodium.so" \
    && ldconfig \
    && rm -rf /var/lib/apt/lists/*

WORKDIR /opt/lunet-backproxy

COPY . .

ARG LUNET_VERSION=v0.21.6
ARG TARGETARCH
RUN set -eux; \
    target_arch="${TARGETARCH:-amd64}"; \
    case "$target_arch" in \
      amd64) asset="lunet-linux-amd64.tar.gz"; digest="371a21c881f1c671e40dc3fe8af55af4b273bbb1a986acebf193afe910fbdfcd" ;; \
      arm64) asset="lunet-linux-arm64.tar.gz"; digest="805f8847a1206224953fc9b7befddbd893f128d246c42eafa440624874a5deb3" ;; \
      *) echo "unsupported Docker architecture: $target_arch" >&2; exit 1 ;; \
    esac; \
    curl -fsSL -o "/tmp/$asset" "https://github.com/lua-lunet/lunet/releases/download/$LUNET_VERSION/$asset"; \
    echo "$digest  /tmp/$asset" | sha256sum -c -; \
    mkdir -p ".lunet/$LUNET_VERSION"; \
    tar -xzf "/tmp/$asset" -C ".lunet/$LUNET_VERSION"; \
    chmod +x scripts/*.sh scripts/docker/*.sh ".lunet/$LUNET_VERSION/lunet-run"; \
    rm -f "/tmp/$asset"

CMD ["bash", "-lc", "scripts/docker/run-dmz.sh"]
