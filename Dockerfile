FROM ubuntu:24.04

ARG RUNNER_VERSION=2.338.2
ARG TARGETARCH=amd64
ARG RUNNER_SHA256

ENV DEBIAN_FRONTEND=noninteractive
SHELL ["/bin/bash", "-o", "pipefail", "-c"]

RUN apt-get update && apt-get install -y \
    curl \
    ca-certificates \
    git \
    jq \
    unzip \
    sudo \
    docker.io \
    && rm -rf /var/lib/apt/lists/*

RUN useradd -m -s /bin/bash runner

WORKDIR /home/runner/actions-runner

RUN case "${TARGETARCH}" in \
      amd64) ARCH=x64 ;; \
      arm64) ARCH=arm64 ;; \
      *) exit 1 ;; \
    esac && \
    curl -fsSL \
    "https://github.com/actions/runner/releases/download/v${RUNNER_VERSION}/actions-runner-linux-${ARCH}-${RUNNER_VERSION}.tar.gz" \
    -o /tmp/runner.tar.gz && \
    if [ -n "${RUNNER_SHA256}" ]; then echo "${RUNNER_SHA256}  /tmp/runner.tar.gz" | sha256sum -c -; else echo "WARNING: runner checksum not supplied" >&2; fi && \
    tar -xzf /tmp/runner.tar.gz && rm /tmp/runner.tar.gz && \
    ./bin/installdependencies.sh

COPY entrypoint.sh /entrypoint.sh

RUN sed -i 's/\r$//' /entrypoint.sh && \
    chmod +x /entrypoint.sh && \
    chown -R runner:runner /home/runner

USER runner

ENTRYPOINT ["/entrypoint.sh"]
