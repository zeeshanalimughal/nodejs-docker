# 03 — Dockerfile Deep Dive

## What is a Dockerfile?

A Dockerfile is a plain text file (named exactly `Dockerfile`, no extension)
containing step-by-step instructions to build a Docker image.

Docker reads it top to bottom. Each instruction = one layer.

---

## Every Dockerfile Instruction Explained

### FROM

**The first instruction in every Dockerfile. Always.**
Specifies the base image to start from.

```dockerfile
FROM node:18-alpine
```

Every image is built on top of another image. The chain eventually reaches
`FROM scratch` — Docker's empty base image.

```dockerfile
# Specific version (recommended for production)
FROM node:18.19.0-alpine3.19

# Multi-stage: give this stage a name
FROM node:18-alpine AS builder

# For truly minimal images (no OS at all, just your binary)
FROM scratch
```

**Why it matters:** The base image determines:
- Available commands (bash, sh, apt, apk, etc.)
- Image size
- Security vulnerabilities inherited from the OS

---

### WORKDIR

Sets the working directory for all subsequent instructions (RUN, COPY, ADD, CMD, ENTRYPOINT).

```dockerfile
WORKDIR /app
```

**What it does internally:**
- Creates the directory if it doesn't exist
- Changes into that directory
- All following COPY, RUN, CMD commands run from here

```dockerfile
# Without WORKDIR — files end up scattered
COPY . /app/myapp/src/
RUN cd /app/myapp/src && node index.js  # must specify full paths everywhere

# With WORKDIR — clean and predictable
WORKDIR /app
COPY . .            # copies to /app/
CMD ["node", "src/index.js"]  # runs from /app/
```

You can use WORKDIR multiple times:
```dockerfile
WORKDIR /app
WORKDIR src          # now at /app/src
WORKDIR ..           # back to /app
```

Best practice: Use an absolute path like `/app`. Avoid relative paths.

---

### COPY

Copies files from your local machine into the image.

```dockerfile
COPY <source-on-your-machine> <destination-in-image>
```

```dockerfile
# Copy a single file
COPY package.json /app/package.json

# Copy multiple specific files
COPY package.json package-lock.json ./

# Copy everything (respects .dockerignore)
COPY . .

# Copy a folder
COPY src/ ./src/

# Copy with a different name
COPY config/prod.json ./config.json

# Copy with ownership (--chown=user:group)
COPY --chown=nodeuser:nodejs src/ ./src/
```

**Why copy package.json FIRST, then code?**

```dockerfile
# CORRECT ORDER — cache-friendly
COPY package*.json ./    # Layer A: rarely changes
RUN npm install          # Layer B: only reruns if Layer A changed
COPY . .                 # Layer C: changes every time you edit code

# WRONG ORDER — kills caching
COPY . .                 # Layer A: changes every time
RUN npm install          # Layer B: ALWAYS reruns (Layer A changed)
```

With the correct order, `npm install` only reruns when you add/remove packages.
With the wrong order, it runs on every build. For large projects, this
can mean 3 minutes vs 30 seconds.

---

### ADD

Like COPY but with superpowers. Can:
- Copy local files (same as COPY)
- Extract .tar.gz archives automatically
- Download from URLs (don't use this — use RUN curl instead for caching)

```dockerfile
# Extract a tar file automatically
ADD app.tar.gz /app/

# Download from URL (avoid — use RUN curl/wget instead)
ADD https://example.com/file.txt /app/  # NOT recommended
```

**Rule: Use COPY for everything. Use ADD only if you specifically need tar extraction.**
COPY is explicit and predictable. ADD has hidden magic.

---

### RUN

Executes a command during the **build** phase. Creates a new layer.

```dockerfile
RUN npm install
RUN apt-get update && apt-get install -y curl
RUN chmod +x /scripts/start.sh
```

**Shell form vs Exec form:**
```dockerfile
# Shell form — runs through /bin/sh -c
RUN npm install

# Exec form — runs directly, no shell
RUN ["npm", "install"]
```

Use shell form for commands that need shell features (&&, pipes, $VARIABLES).
Use exec form when you don't need shell features (slightly safer, no shell injection).

**The && pattern — combine multiple commands into one layer:**
```dockerfile
# Bad — 3 layers, intermediate files get committed to image
RUN apt-get update
RUN apt-get install -y curl wget
RUN rm -rf /var/lib/apt/lists/*

# Good — 1 layer, cleanup happens in same layer so no bloat
RUN apt-get update && \
    apt-get install -y curl wget && \
    rm -rf /var/lib/apt/lists/*
```

The `\` at the end of each line is just a line continuation character for readability.

**Important:** The cleanup `rm -rf /var/lib/apt/lists/*` MUST be in the same
RUN command as the install. If you put it in a separate RUN, the apt cache
is already committed to a layer and the cleanup doesn't reduce image size.

---

### ENV

Sets environment variables that are available both during build AND at runtime.

```dockerfile
ENV NODE_ENV=production
ENV PORT=3000
ENV APP_NAME="My Docker App"

# Multiple in one instruction
ENV NODE_ENV=production \
    PORT=3000 \
    LOG_LEVEL=info
```

Access in your app: `process.env.NODE_ENV`, `process.env.PORT`

**ENV vs ARG:**
- `ENV` → available during build AND in running containers
- `ARG` → only available during build (for build-time parameters)

```dockerfile
# ARG: only exists during build
ARG BUILD_VERSION=1.0.0
RUN echo "Building version $BUILD_VERSION"

# Pass ARG at build time:
# docker build --build-arg BUILD_VERSION=2.0.0 .
```

**Don't put secrets in ENV in Dockerfile** — they get committed to the image
and anyone can see them with `docker inspect`. Use `.env` files or runtime
environment injection instead.

---

### EXPOSE

Documents which port the container listens on.

```dockerfile
EXPOSE 3000
EXPOSE 80
EXPOSE 5432
```

**CRITICAL: EXPOSE does NOT publish the port.** It's documentation only.
Think of it as a label: "this container expects traffic on port 3000."

To actually publish the port, use `-p` when running:
```bash
docker run -p 8080:3000 my-app
# 8080 = port on YOUR machine
# 3000 = port inside the container (matches EXPOSE)
```

EXPOSE is useful for:
- Documentation (developers know what port to map)
- Docker Compose (services on the same network can communicate on this port)

---

### CMD

Defines the **default command** that runs when the container starts.

```dockerfile
# Exec form (recommended) — runs directly
CMD ["node", "src/index.js"]

# Shell form — runs through /bin/sh -c
CMD node src/index.js
```

**Only one CMD per Dockerfile.** If you write multiple, only the last one runs.

CMD can be overridden at runtime:
```bash
docker run my-app node --version    # overrides CMD, runs node --version instead
```

---

### ENTRYPOINT

Similar to CMD but harder to override. Sets the main process for the container.

```dockerfile
ENTRYPOINT ["dumb-init", "--"]
CMD ["node", "src/index.js"]
```

When you combine ENTRYPOINT and CMD:
- ENTRYPOINT = the fixed command (always runs)
- CMD = default arguments passed to ENTRYPOINT

```bash
# What actually runs:
dumb-init -- node src/index.js

# If user overrides CMD:
docker run my-app node --version
# Runs: dumb-init -- node --version
# (ENTRYPOINT stays, CMD is replaced)
```

**Why `dumb-init` as ENTRYPOINT?**

Without it, your Node.js process runs as PID 1. Linux PID 1 has special
responsibilities: it must forward signals to child processes.

Node.js doesn't handle this correctly. When Docker sends SIGTERM to stop
the container, PID 1 (Node.js) should forward it to child processes.
Without dumb-init, signals get lost and Docker has to force-kill after 10 seconds.

dumb-init is a tiny binary that properly handles PID 1 responsibilities,
forwards signals, and reaps zombie processes.

```dockerfile
RUN apk add --no-cache dumb-init
ENTRYPOINT ["dumb-init", "--"]
CMD ["node", "src/index.js"]
```

---

### HEALTHCHECK

Tells Docker how to test if the container is healthy.

```dockerfile
HEALTHCHECK --interval=30s --timeout=3s --start-period=10s --retries=3 \
  CMD wget -qO- http://localhost:3000/health || exit 1
```

Options:
- `--interval=30s` — check every 30 seconds
- `--timeout=3s` — if check doesn't respond in 3s, it's a failure
- `--start-period=10s` — don't start checking for 10s (let app boot up)
- `--retries=3` — must fail 3 times in a row to be "unhealthy"

Container states: `starting` → `healthy` | `unhealthy`

Docker Compose `depends_on: condition: service_healthy` waits for the
health check to pass before starting dependent services.

---

### USER

Switches to a non-root user for subsequent instructions.

```dockerfile
# Create a system group and user
RUN addgroup -g 1001 -S nodejs && \
    adduser -S nodeuser -u 1001 -G nodejs

# Switch to that user
USER nodeuser
```

**Why not run as root?**

By default, processes in containers run as root (UID 0). If an attacker
exploits your app and escapes the container, they'd have root on the host.

Running as a non-root user limits blast radius. The process can only do
what that user is allowed to do.

Best practice: Create a dedicated user, switch to it before CMD/ENTRYPOINT.

---

### VOLUME

Declares that a path inside the container should be a mountable volume.

```dockerfile
VOLUME /var/lib/postgresql/data
```

Like EXPOSE, this is mostly documentation. It tells Docker (and other developers)
that this path contains persistent data that should be mounted externally.

In practice, volumes are usually defined in docker-compose.yml, not the Dockerfile.

---

### ARG

Build-time variables. Only available during `docker build`, not in running containers.

```dockerfile
ARG NODE_VERSION=18
FROM node:${NODE_VERSION}-alpine

ARG BUILD_ENV=production
RUN echo "Building for $BUILD_ENV"
```

Pass at build time:
```bash
docker build --build-arg NODE_VERSION=20 --build-arg BUILD_ENV=staging .
```

**ARG vs ENV:**
```dockerfile
ARG  BUILD_DATE          # Only during build
ENV  APP_VERSION=1.0.0   # During build AND in containers
```

---

### LABEL

Adds metadata to the image.

```dockerfile
LABEL maintainer="you@example.com"
LABEL version="1.0.0"
LABEL description="Production Node.js API"
LABEL org.opencontainers.image.source="https://github.com/you/repo"
```

View labels:
```bash
docker inspect my-app | grep Labels -A 10
```

---

## .dockerignore — Controlling What COPY Copies

`.dockerignore` works like `.gitignore` but for Docker builds.
When Docker processes `COPY . .`, it excludes everything in `.dockerignore`.

```
# .dockerignore
node_modules/         # Don't copy! npm install runs fresh inside
.git/                 # Git history not needed in prod
.env                  # Secrets must NOT be in the image
*.log                 # Log files
coverage/             # Test coverage reports
.DS_Store             # Mac OS noise
Dockerfile*           # The Dockerfiles themselves
docker-compose*.yml   # Compose files
README.md             # Documentation
```

**Why node_modules matters:**
Without `.dockerignore`, `COPY . .` would copy your local `node_modules`
(possibly gigabytes, built for your OS) into the image. Then `npm install`
runs again and creates ANOTHER `node_modules`. Doubled work, doubled size,
and your OS-specific binaries break inside the Linux container.

---

## Complete Dockerfile from This Project (Annotated)

```dockerfile
# ════ STAGE 1: Builder ═══════════════════════════════════════════
# Install ALL deps (including devDependencies)
# This stage won't appear in the final image
FROM node:18-alpine AS builder

WORKDIR /app

# Copy package files first (caching optimization)
# If these haven't changed, Docker reuses the npm install cache
COPY package*.json ./

# Install production deps only
# npm ci is stricter than npm install:
#   - Requires package-lock.json
#   - Installs exact versions
#   - Faster and more deterministic
RUN npm ci --only=production

# ════ STAGE 2: Production ════════════════════════════════════════
# Start fresh — only copy what's needed to run
FROM node:18-alpine AS production

# dumb-init handles PID 1 responsibilities (signal forwarding)
RUN apk add --no-cache dumb-init

# Create non-root user for security
RUN addgroup -g 1001 -S nodejs && \
    adduser -S nodeuser -u 1001 -G nodejs

WORKDIR /app

# Copy only production node_modules from builder stage
# --from=builder pulls from Stage 1
# --chown sets ownership to our non-root user
COPY --from=builder --chown=nodeuser:nodejs /app/node_modules ./node_modules

# Copy source code with correct ownership
COPY --chown=nodeuser:nodejs src/ ./src/
COPY --chown=nodeuser:nodejs package.json ./

# Switch to non-root user
USER nodeuser

# Document the port (informational only)
EXPOSE 3000

# Health check — Docker polls this to determine container health
HEALTHCHECK --interval=30s --timeout=3s --start-period=10s --retries=3 \
  CMD wget -qO- http://localhost:3000/health || exit 1

# dumb-init wraps our process for proper signal handling
ENTRYPOINT ["dumb-init", "--"]
CMD ["node", "src/index.js"]
```

---

## Dockerfile Best Practices Summary

1. **Use specific image tags** — never `latest` in production
2. **Copy dependency files first, then code** — caching optimization
3. **Combine RUN commands** — fewer layers, smaller image
4. **Always clean up in the same RUN** — `rm -rf /var/lib/apt/lists/*`
5. **Use .dockerignore** — keep build context small
6. **Use non-root USER** — security principle of least privilege
7. **Add HEALTHCHECK** — enables `depends_on: condition: service_healthy`
8. **Use dumb-init or tini** — proper PID 1 signal handling
9. **Use multi-stage builds** — production image with no dev tools
10. **Never put secrets in Dockerfile or ENV** — use runtime injection

→ **Next: [04 — Docker Compose Deep Dive](./04-docker-compose-deep-dive.md)**
