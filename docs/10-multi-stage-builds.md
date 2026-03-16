# 10 — Multi-Stage Builds

## The Problem: Fat Production Images

A typical Node.js app needs two types of packages:
- **devDependencies**: nodemon, TypeScript compiler, test frameworks, linters
- **dependencies**: express, pg, helmet — what the app actually needs to RUN

Without multi-stage builds:
```dockerfile
FROM node:18-alpine
WORKDIR /app
COPY package*.json ./
RUN npm install             # installs EVERYTHING including devDependencies
COPY . .
CMD ["node", "src/index.js"]
```

This image contains TypeScript compiler, mocha, nodemon, eslint, etc. —
tools you only need during development. They add ~100MB and security risk.

---

## Multi-Stage Builds: The Solution

A single Dockerfile can have multiple `FROM` instructions. Each `FROM` starts
a new stage. The final image is ONLY the last stage (or whichever stage you target).

Earlier stages are used as intermediate builders and are discarded.

```dockerfile
# ═══ STAGE 1: Builder ══════════════════════════════════════════════
# Install everything, compile, prepare
FROM node:18-alpine AS builder

WORKDIR /app
COPY package*.json ./
RUN npm ci                  # install ALL deps (including dev)
COPY . .
RUN npm run build           # compile TypeScript → JavaScript (if applicable)

# ═══ STAGE 2: Production ═══════════════════════════════════════════
# Start fresh — only copy what's needed to run
FROM node:18-alpine AS production

WORKDIR /app
COPY package*.json ./
RUN npm ci --only=production  # only production deps

# Copy compiled output FROM the builder stage
# --from=builder references Stage 1 by its AS name
COPY --from=builder /app/dist ./dist

CMD ["node", "dist/index.js"]
```

**What gets discarded:** All of Stage 1 — the full node_modules with devDeps,
TypeScript compiler, source `.ts` files, test files, build scripts.

**What's in the final image:** Node.js runtime + production deps + compiled JS only.

---

## This Project's Multi-Stage Build

```dockerfile
# Stage 1: Install production dependencies
FROM node:18-alpine AS builder
WORKDIR /app
COPY package*.json ./
RUN npm ci --only=production      # only prod deps, no devDeps

# Stage 2: Production runtime
FROM node:18-alpine AS production
RUN apk add --no-cache dumb-init
RUN addgroup -g 1001 -S nodejs && adduser -S nodeuser -u 1001 -G nodejs
WORKDIR /app

# Copy node_modules from Stage 1 — clean, production only
COPY --from=builder --chown=nodeuser:nodejs /app/node_modules ./node_modules

# Copy source code
COPY --chown=nodeuser:nodejs src/ ./src/
COPY --chown=nodeuser:nodejs package.json ./

USER nodeuser
EXPOSE 3000
HEALTHCHECK ...
ENTRYPOINT ["dumb-init", "--"]
CMD ["node", "src/index.js"]
```

This project doesn't use TypeScript, so there's no compilation step.
The multi-stage build here achieves:
1. Clean installation of only production deps (no contamination from devDeps)
2. Security hardening in a separate clean stage
3. Keeping the final image minimal

---

## Size Comparison

```bash
# Single-stage with all deps    → ~180MB
# Single-stage with --only=prod → ~145MB  
# Multi-stage (this project)    → ~130MB
# Multi-stage TypeScript app    → ~95MB (no .ts files, no tsc, no ts-node)
```

For a TypeScript app, the difference is dramatic:
- Stage 1: ~400MB (Node + all deps + TypeScript compiler + source files)
- Stage 2 (final): ~95MB (Node + prod deps + compiled JS only)

---

## Targeting a Specific Stage

```bash
# Build only the builder stage (for debugging)
docker build --target builder -t my-app:builder .

# Build the production stage (default, final)
docker build --target production -t my-app:prod .

# In docker-compose.yml:
build:
  context: .
  target: production     # use production stage
```

In `docker-compose.override.yml` (development), we target `builder`:
```yaml
build:
  target: builder   # has devDependencies like nodemon
command: ["node_modules/.bin/nodemon", "src/index.js"]
```

---

## Multi-Stage for Different Languages

### Python

```dockerfile
FROM python:3.12-alpine AS builder
WORKDIR /app
COPY requirements.txt .
RUN pip install --target=/app/packages -r requirements.txt

FROM python:3.12-alpine AS production
WORKDIR /app
COPY --from=builder /app/packages ./packages
COPY src/ ./src/
ENV PYTHONPATH=/app/packages
CMD ["python", "src/main.py"]
```

### Go (most dramatic size reduction)

```dockerfile
FROM golang:1.21-alpine AS builder
WORKDIR /app
COPY go.mod go.sum ./
RUN go mod download
COPY . .
RUN CGO_ENABLED=0 go build -o server .

FROM scratch AS production       # scratch = empty image, 0MB!
COPY --from=builder /app/server /server
EXPOSE 8080
CMD ["/server"]
# Final image: ~10MB (just the binary + nothing else)
```

Go compiles to a static binary that needs no OS at all. `FROM scratch` creates
a 0-byte base image. Final image is just your binary. Incredibly small and secure.

→ **Next: [11 — Nginx Reverse Proxy](./11-nginx-reverse-proxy.md)**
