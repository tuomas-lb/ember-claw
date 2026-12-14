# Stage 1: Build sidecar binary
FROM golang:1.26.12-alpine AS builder

RUN apk add --no-cache git

WORKDIR /src

# Cache module downloads before copying source
COPY go.mod go.sum ./
RUN go mod download

# Copy source and build for linux/amd64
COPY . .
RUN CGO_ENABLED=0 GOOS=linux GOARCH=amd64 \
    go build -ldflags="-w -s" -o /sidecar ./cmd/sidecar

# Build the eclaw CLI for in-container fleet control (uses in-cluster ServiceAccount).
RUN CGO_ENABLED=0 GOOS=linux GOARCH=amd64 \
    go build -ldflags="-w -s" -o /eclaw ./cmd/eclaw

# Stage 2: Runtime with development tools (Debian for glibc compatibility with bun/backlog.md)
# Debian 13 (trixie): bookworm is in LTS and leaves several critical library
# advisories unfixed (glib, sqlite, zlib); trixie also brings Python 3.13.
FROM debian:trixie-slim

# Security: take every fixed Debian package at build time (apt-get upgrade), and
# install Node.js from NodeSource (current LTS with a current npm) instead of
# Debian's node 18 / npm 9, whose bundled tar, cross-spawn, glob and
# brace-expansion carry known high/critical advisories.
ARG NODE_MAJOR=22
RUN apt-get update && apt-get upgrade -y && apt-get install -y --no-install-recommends \
    ca-certificates \
    tzdata \
    # Core utilities
    curl \
    gnupg \
    jq \
    wget \
    bash \
    git \
    openssh-client \
    unzip \
    # Build tools
    make \
    gcc \
    libc6-dev \
    # Python
    python3 \
    python3-pip \
    python3-venv \
    && curl -fsSL https://deb.nodesource.com/setup_${NODE_MAJOR}.x | bash - \
    && apt-get install -y --no-install-recommends nodejs \
    && npm install -g npm@latest \
    && rm -rf /var/lib/apt/lists/* /root/.npm

# Install Go (keep in step with the builder stage: an old toolchain in the
# image is flagged for every stdlib advisory, once per binary under /usr/local/go).
ARG GO_VERSION=1.26.12
RUN curl -fsSL https://go.dev/dl/go${GO_VERSION}.linux-amd64.tar.gz | tar -C /usr/local -xz

# Install Bun
RUN curl -fsSL https://bun.sh/install | bash && \
    mv /root/.bun/bin/bun /usr/local/bin/bun && \
    ln -s /usr/local/bin/bun /usr/local/bin/bunx

# Create non-root user matching PVC ownership expectations
RUN groupadd -g 1000 picoclaw && \
    useradd -u 1000 -g picoclaw -m -d /home/picoclaw -s /bin/bash picoclaw

COPY --from=builder /sidecar /usr/local/bin/sidecar
COPY --from=builder /eclaw /usr/local/bin/eclaw

# GitHub CLI (gh) for coding-agent workflows
RUN curl -fsSL https://cli.github.com/packages/githubcli-archive-keyring.gpg -o /usr/share/keyrings/githubcli-archive-keyring.gpg && \
    echo "deb [arch=amd64 signed-by=/usr/share/keyrings/githubcli-archive-keyring.gpg] https://cli.github.com/packages stable main" > /etc/apt/sources.list.d/github-cli.list && \
    apt-get update && apt-get install -y --no-install-recommends gh && \
    rm -rf /var/lib/apt/lists/*

# System-level git credential helper: when GITHUB_TOKEN is set in the environment,
# https github.com clones/pushes authenticate automatically (no per-repo setup).
RUN git config --system credential."https://github.com".helper \
    '!f() { echo "username=x-access-token"; echo "password=${GITHUB_TOKEN}"; }; f'

# Allow pip install without virtual env (safe in container)
ENV PIP_BREAK_SYSTEM_PACKAGES=1

# Pre-install commonly needed Python packages
RUN pip install --no-cache-dir --break-system-packages requests beautifulsoup4 pyyaml

# Install MCP tools (used by PicoClaw as MCP servers)
RUN npm install -g backlog.md caldav-mcp

# Playwright MCP server + headless chromium. The playwright CLI version is pinned to
# the playwright-core version bundled with @playwright/mcp so browser build numbers match.
# Browsers path is world-readable so the non-root picoclaw user can launch chromium
# (sandbox disabled via --no-sandbox in the MCP server args at runtime).
ENV PLAYWRIGHT_BROWSERS_PATH=/opt/playwright-browsers
RUN npm install -g @playwright/mcp && \
    PW_VERSION=$(node -p "require('$(npm root -g)/@playwright/mcp/node_modules/playwright-core/package.json').version") && \
    npm install -g playwright@"$PW_VERSION" && \
    playwright install --with-deps chromium && \
    chmod -R a+rX /opt/playwright-browsers

# Install Gmail MCP server from local source
COPY tools/gmail-mcp /tmp/gmail-mcp
RUN cd /tmp/gmail-mcp && npm install && npm run build && npm install -g . && rm -rf /tmp/gmail-mcp

# Install cloud CLI tools
# Google Cloud CLI
RUN curl -fsSL https://dl.google.com/dl/cloudsdk/channels/rapid/downloads/google-cloud-cli-linux-x86_64.tar.gz | tar -C /opt -xz && \
    /opt/google-cloud-sdk/install.sh --quiet --path-update=false && \
    ln -s /opt/google-cloud-sdk/bin/gcloud /usr/local/bin/gcloud && \
    ln -s /opt/google-cloud-sdk/bin/gsutil /usr/local/bin/gsutil && \
    ln -s /opt/google-cloud-sdk/bin/bq /usr/local/bin/bq

# AWS CLI v2
RUN curl -fsSL "https://awscli.amazonaws.com/awscli-exe-linux-x86_64.zip" -o /tmp/awscliv2.zip && \
    unzip -q /tmp/awscliv2.zip -d /tmp && \
    /tmp/aws/install && \
    rm -rf /tmp/awscliv2.zip /tmp/aws

# Azure CLI
RUN curl -fsSL https://aka.ms/InstallAzureCLIDeb | bash

# Security: a last upgrade pass picks up fixes for packages the installers above
# pulled in (playwright --with-deps, the gh and azure-cli apt repositories).
RUN apt-get update && apt-get upgrade -y && apt-get autoremove -y && rm -rf /var/lib/apt/lists/*

# Set up Go environment for picoclaw user
ENV GOPATH=/home/picoclaw/go
# pip installs to PVC so packages survive pod restarts
ENV PYTHONUSERBASE=/home/picoclaw/.picoclaw/python
ENV PATH="/home/picoclaw/.picoclaw/python/bin:/home/picoclaw/go/bin:/usr/local/go/bin:${PATH}"
ENV PIP_USER=1

USER picoclaw
WORKDIR /home/picoclaw

EXPOSE 50051 8080

ENTRYPOINT ["sidecar"]
