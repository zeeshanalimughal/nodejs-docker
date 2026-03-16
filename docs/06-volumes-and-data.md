# 06 — Volumes and Data Persistence

## The Problem: Containers Are Ephemeral

Every Docker container is stateless by default. When a container stops and
is removed, everything written inside it is gone. Permanently.

```bash
docker run postgres:15-alpine   # Postgres starts, creates database files
# ... you insert data, create tables ...
docker rm -f my-postgres        # Container deleted — ALL data gone!
```

For a database, this is catastrophic. For a config file, it's annoying.
**Volumes** solve this.

---

## Three Types of Storage

### 1. Named Volumes (Recommended for databases)

Docker manages the storage location. You give it a name; Docker figures out where.

```yaml
services:
  db:
    volumes:
      - postgres_data:/var/lib/postgresql/data

volumes:
  postgres_data:    # declare at top level
```

What happens:
- Docker creates a volume called `postgres_data` (prefixed by project name)
- Postgres writes data to `/var/lib/postgresql/data` inside the container
- That path is transparently backed by the volume on your host
- Stop the container → data safe
- Delete the container → data safe
- `docker compose down` → data safe
- `docker compose down -v` → data DELETED (the `-v` flag means "remove volumes")

**Where is the data actually stored?**
```bash
docker volume inspect docker-project_postgres_data
# Output includes:
# "Mountpoint": "/var/lib/docker/volumes/docker-project_postgres_data/_data"
```

On Linux: `/var/lib/docker/volumes/`
On Mac/Windows: Inside the hidden Linux VM that runs Docker Desktop

### 2. Bind Mounts (Recommended for dev, config files)

You control the exact path on your host machine.

```yaml
volumes:
  # Mount a specific file (config)
  - ./nginx/nginx.conf:/etc/nginx/nginx.conf:ro

  # Mount a directory (dev hot reload)
  - ./src:/app/src
```

What happens:
- The exact folder/file on your host is mounted into the container
- Changes on host immediately visible in container (no rebuild)
- Changes in container immediately visible on host
- Perfect for development (edit code → see changes instantly)
- Perfect for config files (update nginx.conf → just restart Nginx)

**The `:ro` (read-only) flag:**
```yaml
- ./nginx.conf:/etc/nginx/nginx.conf:ro
```
Container can READ but not WRITE to this path. Best practice for config files.
Prevents a compromised Nginx from modifying its own config.

### 3. tmpfs Mounts (In-memory, temporary)

Stored in host memory, never written to disk. Gone when container stops.

```yaml
services:
  app:
    tmpfs:
      - /tmp
      - /run
```

Use for: temporary files that are sensitive (you don't want them on disk),
cache files, session storage during development.

---

## Volume Lifecycle

```bash
# List all volumes
docker volume ls

# Inspect a volume (see where data is stored)
docker volume inspect docker-project_postgres_data

# Create a volume manually
docker volume create my-data

# Remove a specific volume (fails if a container is using it)
docker volume rm my-data

# Remove ALL unused volumes (careful!)
docker volume prune

# Remove volumes when stopping with Compose
docker compose down -v    # ⚠️ This deletes ALL named volumes for this project
```

---

## Database Initialization

PostgreSQL has a feature: on first startup (when the data directory is empty),
it runs every `.sql` and `.sh` file in `/docker-entrypoint-initdb.d/` in alphabetical order.

```yaml
services:
  db:
    volumes:
      - postgres_data:/var/lib/postgresql/data        # persist data
      - ./postgres-init:/docker-entrypoint-initdb.d:ro  # init scripts
```

```
postgres-init/
  01-init.sql    # Create tables (runs first — alphabetical)
  02-seed.sql    # Insert seed data (runs second)
```

**Important:** These scripts only run when the data volume is EMPTY (first launch).
On subsequent starts, Postgres sees existing data and skips init scripts.
This means you can safely have these mounted without worrying about
wiping your database on every restart.

```sql
-- postgres-init/01-init.sql
CREATE TABLE IF NOT EXISTS tasks (
    id          SERIAL PRIMARY KEY,
    title       VARCHAR(255) NOT NULL,
    completed   BOOLEAN DEFAULT FALSE,
    created_at  TIMESTAMPTZ DEFAULT NOW()
);
```

---

## Backup and Restore

### Backup a Postgres database

```bash
# Dump the database to a local file
docker compose exec db pg_dump -U myuser mydb > backup.sql

# Dump compressed
docker compose exec db pg_dump -U myuser mydb | gzip > backup.sql.gz
```

### Restore a backup

```bash
# Restore from SQL file
cat backup.sql | docker compose exec -T db psql -U myuser -d mydb

# Restore compressed
gunzip -c backup.sql.gz | docker compose exec -T db psql -U myuser -d mydb
```

### Copy files between host and container

```bash
# Copy from container to host
docker cp todo_db:/var/lib/postgresql/data/pg_hba.conf ./pg_hba.conf

# Copy from host to container
docker cp ./my-file.txt todo_app:/app/my-file.txt
```

---

## Development Workflow with Volumes

In `docker-compose.override.yml`, we mount the source code:

```yaml
services:
  app:
    volumes:
      - ./src:/app/src:ro
```

With nodemon running, the flow is:
1. You edit `src/index.js` on your host
2. The bind mount makes the change instantly visible inside the container
3. nodemon detects the file change and restarts Node.js
4. Your change is live in ~1 second — no rebuild needed

**Without this volume mount:**
- Edit `src/index.js`
- Run `docker compose up --build` (rebuild image — takes 30-60 seconds)
- Changes visible

**With volume mount + nodemon:**
- Edit `src/index.js`
- Change visible in ~1 second

This is why we have the override file: fast dev iteration without sacrificing
a proper production build setup.

→ **Next: [07 — Environment Variables](./07-environment-variables.md)**
