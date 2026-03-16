# 02 — Images and Layers

## What is a Docker Image?

A Docker image is a **read-only, layered snapshot** of a filesystem and its
metadata. It contains everything needed to run an application:
- A base OS (Ubuntu, Alpine, Debian, etc.)
- Runtime (Node.js, Python, Java, etc.)
- Application code
- Dependencies (node_modules, pip packages, etc.)
- Configuration files
- Environment variable defaults

An image is not a running thing — it's a template. When you run an image,
Docker creates a container from it.

Think of it like this:
- Image = a cake mold
- Container = a cake made from that mold

You can make 100 cakes from one mold. The mold never changes.

---

## How Layers Work

This is one of Docker's most important features.

Every instruction in a Dockerfile creates a new **layer** on top of the previous
one. The final image is a stack of all these layers.

```dockerfile
FROM node:18-alpine       # Layer 1: ~45MB (Alpine Linux + Node.js)
WORKDIR /app              # Layer 2: ~0MB  (just sets metadata)
COPY package*.json ./     # Layer 3: ~1KB  (two small files)
RUN npm install           # Layer 4: ~30MB (node_modules)
COPY . .                  # Layer 5: ~50KB (your code)
```

Visualized:

```
┌─────────────────────────────────┐  ← Layer 5: Your app code
├─────────────────────────────────┤  ← Layer 4: node_modules
├─────────────────────────────────┤  ← Layer 3: package.json
├─────────────────────────────────┤  ← Layer 2: WORKDIR metadata
├─────────────────────────────────┤  ← Layer 1: Node.js + Alpine OS
└─────────────────────────────────┘
```

### Why layers matter: Caching

Docker caches each layer. When you rebuild, it only re-runs layers that
have changed — and every layer AFTER the changed one.

Example: You change `server.js` and rebuild.

```
Layer 1: FROM node:18-alpine    → CACHED ✓  (Node.js didn't change)
Layer 2: WORKDIR /app           → CACHED ✓  (didn't change)
Layer 3: COPY package*.json ./  → CACHED ✓  (package.json didn't change)
Layer 4: RUN npm install        → CACHED ✓  (dependencies didn't change)
Layer 5: COPY . .               → REBUILT ↺ (server.js changed → cache miss)
```

Only Layer 5 is rebuilt. npm install is NOT re-run. This is fast.

Now imagine you did it in the WRONG order:

```dockerfile
FROM node:18-alpine
WORKDIR /app
COPY . .               # Copy everything first
RUN npm install        # Then install
```

You change `server.js` and rebuild:

```
Layer 1: FROM node:18-alpine  → CACHED ✓
Layer 2: WORKDIR /app         → CACHED ✓
Layer 3: COPY . .             → REBUILT ↺  (server.js changed → cache miss)
Layer 4: RUN npm install      → REBUILT ↺  (previous layer changed, must re-run)
```

Now npm install runs every time you change ANY file. Slow.

**Rule: Put things that change LESS OFTEN higher up. Put things that change
MORE OFTEN lower down.**

### Layers are shared across images

If you have 10 images that all start with `FROM node:18-alpine`, they all share
the exact same Layer 1. It's stored once on disk, referenced 10 times.

This is why pulling a new image that shares layers with an existing one is fast —
Docker only downloads the layers you don't already have.

---

## Image Tags

Every image has a name and an optional tag:

```
nginx:1.25-alpine
 │     │    │
 │     │    └── variant (Alpine Linux = smaller)
 │     └──── version
 └──── image name
```

Without a tag, Docker assumes `latest`:
```bash
docker pull nginx         # same as docker pull nginx:latest
```

**Never use `latest` in production.** It changes when new versions release
and will break your build unpredictably.

```dockerfile
# Bad — what version is this? It'll change.
FROM node:latest

# Good — specific, reproducible
FROM node:18.19.0-alpine3.19
```

---

## Common Base Images

| Image | Size | Use for |
|-------|------|---------|
| `ubuntu:22.04` | ~77MB | General purpose, familiar tools |
| `debian:bookworm-slim` | ~75MB | Debian with minimal packages |
| `alpine:3.19` | ~7MB | Minimal, security-focused |
| `node:18-alpine` | ~110MB | Node.js apps |
| `node:18-slim` | ~240MB | Node.js, more tools available |
| `python:3.12-alpine` | ~50MB | Python apps |
| `nginx:alpine` | ~11MB | Nginx web server |
| `postgres:15-alpine` | ~230MB | PostgreSQL database |

**Alpine vs slim vs full:**
- **Alpine** = smallest, based on Alpine Linux, uses `apk` package manager
- **slim** = Debian-based but stripped of non-essential packages
- **full** (no suffix) = Debian-based, all tools included, largest

Alpine is smallest but occasionally causes issues with packages that need
glibc (Alpine uses musl libc). If you hit weird library errors, try slim instead.

---

## Docker Hub: The Public Registry

Docker Hub (hub.docker.com) is the default registry. It hosts:
- **Official images:** Maintained by Docker or the software vendor.
  Examples: `node`, `postgres`, `nginx`, `python`, `redis`
- **Verified publisher images:** From trusted companies. Examples: `mongodb/mongodb-community-server`
- **Community images:** From anyone. Format: `username/image-name`

### Pulling images

```bash
# Pull the latest Node.js image
docker pull node:18-alpine

# Pull a specific image
docker pull postgres:15.4-alpine3.18
```

### Listing your local images

```bash
docker images
# REPOSITORY   TAG          IMAGE ID       CREATED       SIZE
# node         18-alpine    a1b2c3d4e5f6   2 days ago    131MB
# postgres     15-alpine    b2c3d4e5f6a7   1 week ago    237MB
# nginx        alpine       c3d4e5f6a7b8   2 weeks ago   41MB
```

### Removing images

```bash
docker rmi nginx:alpine           # Remove specific image
docker image prune                # Remove all unused (untagged) images
docker image prune -a             # Remove ALL images not used by a container
```

---

## Building Your Own Image

```bash
# Build from Dockerfile in current directory
# -t names the image (tag)
docker build -t my-app .

# Build with a specific tag version
docker build -t my-app:1.0.0 .

# Build targeting a specific stage (multi-stage builds)
docker build --target production -t my-app:prod .

# Build without cache (force full rebuild)
docker build --no-cache -t my-app .

# See build progress in detail
docker build --progress=plain -t my-app .
```

### Inspecting an image

```bash
# See image details, layers, config
docker inspect my-app

# See each layer and its size
docker history my-app
# IMAGE          CREATED        CREATED BY                SIZE
# a1b2c3d4e5f6   2 minutes ago  CMD ["node" "src/index…   0B
# b2c3d4e5f6a7   2 minutes ago  COPY . .                  52kB
# c3d4e5f6a7b8   3 minutes ago  RUN npm install           31MB
```

---

## In This Project

The `Dockerfile` in this project builds a two-stage image:

Stage 1 (`builder`):
- Starts from `node:18-alpine`
- Installs ALL dependencies (including devDependencies)
- Result: ~200MB with all build tools

Stage 2 (`production`):
- Starts fresh from `node:18-alpine`
- Copies only production `node_modules` from Stage 1
- Result: ~130MB with no dev tools or build artifacts

Only Stage 2 is the final image. Stage 1 is discarded.

→ **Next: [03 — Dockerfile Deep Dive](./03-dockerfile-deep-dive.md)**
