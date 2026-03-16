# 04 — Docker Compose Deep Dive

## What is Docker Compose?

Docker Compose is a tool for defining and running **multi-container** Docker apps.

Without Compose, running a Node.js + Postgres + Nginx stack would mean:
```bash
# 3 separate long commands with lots of flags to remember
docker run -d --name db \
  --network mynet \
  -e POSTGRES_USER=myuser \
  -e POSTGRES_PASSWORD=secret \
  -e POSTGRES_DB=mydb \
  -v postgres_data:/var/lib/postgresql/data \
  postgres:15-alpine

docker run -d --name app \
  --network mynet \
  -e DATABASE_URL=postgres://myuser:secret@db:5432/mydb \
  --health-cmd="wget -qO- http://localhost:3000/health" \
  my-node-app

docker run -d --name nginx \
  --network mynet \
  -p 80:80 \
  -v ./nginx.conf:/etc/nginx/nginx.conf:ro \
  nginx:alpine
```

With Compose: **one file, one command.**
```bash
docker compose up -d
```

---

## The docker-compose.yml Structure

```yaml
version: '3.8'    # Compose file format version

services:         # The containers you want to run
  db:             # ...
  app:            # ...
  nginx:          # ...

networks:         # Custom networks
  backend_network:
  frontend_network:

volumes:          # Persistent storage
  postgres_data:
```

---

## Every Field Explained

### `version`

```yaml
version: '3.8'
```

Specifies the Compose file format version. Version 3.8 is the current recommended
version for production. This is NOT the version of Docker Compose itself —
it's the schema version of the file format.

Newer versions add new features. `3.8` supports health check conditions,
resource limits, and all the features used in this project.

---

### `services`

Each entry under `services` is a container. The key name (e.g., `db`, `app`,
`nginx`) becomes the container's **hostname** on the Docker network.

This is how `DATABASE_URL: postgres://myuser:secret@db:5432/mydb` works —
`db` is the hostname, and Docker's internal DNS resolves it to the `db` container's IP.

---

### `image` vs `build`

```yaml
services:
  # Use an existing image from Docker Hub
  db:
    image: postgres:15-alpine

  # Build from a Dockerfile
  app:
    build:
      context: .              # Where to find the Dockerfile (current dir)
      dockerfile: Dockerfile  # Name of the Dockerfile
      target: production      # Which stage in a multi-stage build
```

`context` is the "build context" — the folder Docker sends to the build daemon.
Usually `.` (current directory). Everything in this folder becomes accessible
to the Dockerfile (unless excluded by `.dockerignore`).

---

### `container_name`

```yaml
container_name: todo_db
```

Optional. Gives the container a readable name in `docker ps`, `docker logs`, etc.

Without it, Compose auto-generates names like `docker-project-db-1`.

**Note:** If you set container_name, you can't scale that service to multiple
replicas (each needs a unique name). Omit it if you plan to scale.

---

### `environment`

Sets environment variables inside the container.

```yaml
# Inline values (value is in the compose file)
environment:
  NODE_ENV: production
  PORT: 3000

# Reads from .env file on your host (value is NOT in the compose file)
environment:
  POSTGRES_PASSWORD: ${DB_PASSWORD}   # reads from .env

# Or just reference the variable name — Compose reads it from the shell or .env
environment:
  - DB_PASSWORD                       # = $DB_PASSWORD from host environment
```

**Security hierarchy (least to most secure):**
1. Hardcoded in docker-compose.yml — visible to anyone reading the file
2. From `.env` file — not committed (if .gitignored), but on disk
3. From shell environment — injected at runtime, not stored in files
4. From secrets manager (Vault, AWS Secrets Manager) — most secure

For this project we use approach #2 via `.env` file.

---

### `env_file`

Load multiple environment variables from a file:

```yaml
services:
  app:
    env_file:
      - .env            # load all variables from .env
      - .env.local      # override with local-specific values
```

The `env_file` approach is cleaner than listing each variable when there are many.

---

### `ports`

Maps ports between host and container:

```yaml
ports:
  - "80:80"      # "host_port:container_port"
  - "3000:3000"
  - "5432:5432"
```

Format: `"HOST:CONTAINER"`

```yaml
# Specific host port → container port
- "8080:3000"    # localhost:8080 → container:3000

# Any available host port → container port (Docker picks the host port)
- "3000"         # run `docker port <container>` to see which port was assigned

# Bind to specific host interface only (security: only localhost can access)
- "127.0.0.1:5432:5432"   # only accessible from the machine itself, not the network
```

**Production security tip:** Only expose ports that truly need to be public.
In this project:
- Nginx: `80:80` — public (it's the front door)
- App: NOT exposed — only Nginx reaches it via Docker network
- DB: NOT exposed — only App reaches it via Docker network

---

### `volumes`

```yaml
volumes:
  # Named volume (Docker manages storage location)
  - postgres_data:/var/lib/postgresql/data

  # Bind mount (maps a specific path from your host)
  - ./nginx.conf:/etc/nginx/nginx.conf

  # Bind mount, read-only (container can't modify the file)
  - ./nginx.conf:/etc/nginx/nginx.conf:ro

  # Bind mount a directory
  - ./src:/app/src
```

**Named volumes** (`postgres_data:/path`):
- Docker manages where the data lives on your host
- Data persists when the container stops or is deleted
- Survive `docker compose down` (use `docker compose down -v` to delete)
- Best for databases and other stateful data

**Bind mounts** (`./local:/container`):
- You control exactly which folder on your host is mounted
- Changes on host appear instantly in container (no rebuild needed)
- Perfect for config files and development hot-reload
- `./` means relative to the docker-compose.yml file location

**Read-only (`:ro`)**:
- Container can read the file but cannot write to it
- Use for config files — prevents container from accidentally modifying them
- Security best practice: if the container doesn't need to write, don't let it

---

### `networks`

```yaml
services:
  nginx:
    networks:
      - frontend_network

  app:
    networks:
      - frontend_network   # can talk to nginx
      - backend_network    # can talk to db

  db:
    networks:
      - backend_network

networks:
  frontend_network:
    driver: bridge
  backend_network:
    driver: bridge
```

**Why multiple networks?**

Security isolation. If nginx is compromised, it can only reach `app`.
It CANNOT reach `db` because they're on different networks.

```
Internet → nginx (frontend_network) → app (backend_network) → db
                          ✗ nginx cannot reach db directly ✗
```

**Default network:**
If you don't specify any networks, Compose creates a single default network
and all services join it. Fine for development, not ideal for production.

**Network drivers:**
- `bridge` — default, creates a private network on the host
- `host` — container shares host's network (no isolation, fast)
- `overlay` — for Docker Swarm multi-host networking

---

### `depends_on`

Controls startup order between services.

```yaml
services:
  app:
    depends_on:
      db:
        condition: service_healthy   # wait for db health check to pass

  nginx:
    depends_on:
      app:
        condition: service_healthy   # wait for app health check to pass
```

**Three conditions:**
- `service_started` — container has started (default, doesn't mean it's ready)
- `service_healthy` — container's HEALTHCHECK is passing (actually ready)
- `service_completed_successfully` — for one-off tasks that run and exit

**Common mistake:** Using `depends_on` without health checks.

```yaml
# Wrong — db container starts, but Postgres isn't ready yet
depends_on:
  - db

# Right — waits until Postgres can actually accept connections
depends_on:
  db:
    condition: service_healthy
```

---

### `healthcheck`

Defines how to check if this service is healthy.

```yaml
healthcheck:
  test: ["CMD-SHELL", "pg_isready -U ${DB_USER} -d ${DB_NAME}"]
  interval: 10s       # check every 10 seconds
  timeout: 5s         # fail if no response in 5 seconds
  retries: 5          # mark unhealthy after 5 consecutive failures
  start_period: 30s   # don't count failures for first 30s (startup grace period)
```

`test` options:
```yaml
# CMD-SHELL: runs through shell (can use shell features)
test: ["CMD-SHELL", "curl -f http://localhost/health || exit 1"]

# CMD: runs directly without shell
test: ["CMD", "pg_isready", "-U", "postgres"]

# NONE: disable health check
test: ["NONE"]
```

**Health states:**
- `starting` — container started, waiting for start_period to pass
- `healthy` — last check passed
- `unhealthy` — failed retries times in a row

---

### `restart`

What to do if the container stops unexpectedly.

```yaml
restart: unless-stopped   # restart unless manually stopped
restart: always           # always restart (even after docker daemon restarts)
restart: on-failure       # only restart if exit code is non-zero
restart: "no"             # never restart (default)
```

`unless-stopped` is the right choice for production services.
It restarts on crashes and on server reboot, but respects `docker compose stop`.

---

### `deploy` (Resource Limits)

```yaml
deploy:
  resources:
    limits:
      cpus: '0.5'     # max 50% of one CPU core
      memory: 256M    # max 256 MB RAM
    reservations:
      cpus: '0.1'     # guaranteed minimum CPU
      memory: 128M    # guaranteed minimum RAM
```

**Why set limits?**

Without limits, a memory leak in one container can consume all host RAM,
crashing all other containers. Limits contain the blast radius.

**Why set reservations?**

Docker Swarm uses reservations for scheduling. In single-host Compose,
they don't enforce minimum resources but serve as documentation.

---

### `command`

Override the CMD from the Dockerfile:

```yaml
services:
  app:
    command: ["node", "--inspect", "src/index.js"]   # debug mode
```

Or in docker-compose.override.yml for development:
```yaml
services:
  app:
    command: ["node_modules/.bin/nodemon", "src/index.js"]  # hot reload
```

---

## The Override Pattern (Dev vs Prod)

This project uses two files:
- `docker-compose.yml` — production settings
- `docker-compose.override.yml` — development overrides

Docker Compose automatically **merges** these files when you run `docker compose up`.
In the merged result, the override file wins on conflicting keys.

```bash
# Development (uses both files, merges them)
docker compose up

# Production (explicitly use only the main file)
docker compose -f docker-compose.yml up -d
```

You can also be explicit:
```bash
docker compose -f docker-compose.yml -f docker-compose.override.yml up
```

**What gets overridden in development:**
- `command`: nodemon instead of node (hot reload)
- `ports`: expose app port 3000 and db port 5432 for local debugging
- `volumes`: bind mount source code so edits don't require rebuild
- `build.target`: builder stage (has devDependencies like nodemon)

---

## Named Volumes Declaration

Volumes used by services must be declared at the top level:

```yaml
volumes:
  postgres_data:       # basic declaration, uses local driver
    driver: local

  postgres_data:       # with options
    driver: local
    driver_opts:
      type: none
      o: bind
      device: /data/postgres  # store data at a specific host path
```

**Volume lifecycle:**
```bash
docker compose up          # creates volumes if they don't exist
docker compose down        # stops containers, KEEPS volumes
docker compose down -v     # stops containers, DELETES volumes (careful!)
docker volume ls           # list all volumes
docker volume inspect postgres_data  # see where data is stored
```

---

## Useful Compose Commands

```bash
# Start all services (builds images if needed)
docker compose up

# Start in background (detached mode)
docker compose up -d

# Build images without starting
docker compose build

# Build and start (force rebuild)
docker compose up --build -d

# Stop all containers (keeps volumes and networks)
docker compose down

# Stop and remove volumes (deletes DB data!)
docker compose down -v

# Show running containers and health status
docker compose ps

# Follow logs from all services
docker compose logs -f

# Follow logs from specific service
docker compose logs -f app

# Run a command in a running container
docker compose exec app sh
docker compose exec db psql -U myuser -d mydb

# Run a one-off command in a new container (doesn't need service to be running)
docker compose run --rm app node --version

# Scale a service to multiple instances
docker compose up -d --scale app=3

# Restart a specific service
docker compose restart app

# Pull latest images
docker compose pull
```

→ **Next: [05 — Networking](./05-networking.md)**
