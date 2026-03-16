# 13 — Debugging Docker Containers

## The Debugging Mindset

When something goes wrong in Docker, the answer is almost always in one of:
1. **Container logs** — what did the process print?
2. **Container status** — is it running? healthy? exited?
3. **Inside the container** — can I shell in and investigate?
4. **Network** — can container A reach container B?

Work through these in order.

---

## Step 1: Check Status

```bash
docker compose ps
```

Output to understand:
```
NAME         IMAGE      COMMAND               STATUS
todo_db      postgres   "docker-entrypoint…"  Up (healthy)      ← 
todo_app     node-app   "dumb-init -- node…"  Up (unhealthy)    ← problem!
todo_nginx   nginx      "/docker-entrypoin…"  Exit 1            ← crashed!
```

**STATUS meanings:**
- `Up (healthy)` — running and health check passing ✓
- `Up (unhealthy)` — running but health check failing ✗
- `Up` — running (no health check configured)
- `Up (starting)` — starting, health check in start_period
- `Exit 0` — exited cleanly (normal for one-off tasks)
- `Exit 1` — crashed with error ✗
- `Restarting` — crashed and trying to restart (restart policy active)

---

## Step 2: Read the Logs

```bash
# All services
docker compose logs

# Specific service (most useful)
docker compose logs app

# Follow in real time
docker compose logs -f app

# Last N lines
docker compose logs --tail=50 app

# With timestamps
docker compose logs -t app
```

**Common log patterns:**

```
# App crashed — look for error before the crash
Error: connect ECONNREFUSED 172.18.0.2:5432
    at TCPConnectWrap.afterConnect [as oncomplete]
```
→ App can't reach the database. Is `db` healthy? Are they on the same network?

```
# Missing environment variable
Error: DATABASE_URL is not defined
```
→ .env file not loaded, or variable name typo.

```
# Port already in use
Error: listen EADDRINUSE: address already in use :::3000
```
→ Something else is already on port 3000 on your host.

```
# Postgres not ready yet
pg: Connection refused
```
→ App started before db was ready. Need `depends_on: condition: service_healthy`.

---

## Step 3: Shell Into the Container

```bash
# Open interactive shell
docker compose exec app sh        # Alpine uses sh (no bash)
docker compose exec app bash      # Debian/Ubuntu

# If container has crashed (can't exec into crashed container):
docker compose run --rm app sh    # starts a NEW container with same image

# Useful commands once inside:
ls /app                    # check files are there
cat /app/src/index.js      # check file contents
env                        # see all environment variables
ping db                    # test network connectivity to db container
curl http://db:5432        # test if db port is reachable
wget -qO- http://localhost:3000/health   # test health endpoint from inside
node --version             # verify Node.js version
```

---

## Step 4: Inspect Container Details

```bash
# Full JSON details of a container
docker inspect todo_app

# Specific fields
docker inspect todo_app --format '{{.State.Status}}'
docker inspect todo_app --format '{{.State.ExitCode}}'
docker inspect todo_app --format '{{.State.Error}}'
docker inspect todo_app --format '{{range .NetworkSettings.Networks}}{{.IPAddress}}{{end}}'

# Health check history (last 5 results)
docker inspect todo_app --format '{{json .State.Health}}' | python3 -m json.tool
```

---

## Common Problems and Solutions

### Problem: "Connection refused" to database

```
Error: connect ECONNREFUSED db:5432
```

**Checklist:**
```bash
# Is db running?
docker compose ps db

# Is db healthy?
docker compose ps db    # look for "(healthy)"

# Can app reach db on the network?
docker compose exec app sh
# inside: ping db
# inside: nc -z db 5432 && echo "reachable" || echo "unreachable"

# Is DATABASE_URL set correctly?
docker compose exec app env | grep DATABASE
```

**Fixes:**
- Add health check to `db` service
- Add `depends_on: db: condition: service_healthy` to `app` service
- Check DB_USER, DB_PASSWORD, DB_NAME match between .env and postgres init

---

### Problem: Container keeps restarting

```bash
docker compose ps
# todo_app   Restarting (1) 5 seconds ago
```

```bash
# Check exit code and logs
docker compose logs app

# Disable restart to investigate
# In docker-compose.yml temporarily:
#   restart: "no"
# Then:
docker compose up app
# Watch it fail and see the error before it disappears
```

---

### Problem: "Port already in use"

```
Error response from daemon: driver failed programming external connectivity:
Bind for 0.0.0.0:80 failed: port is already allocated
```

```bash
# Find what's using port 80
sudo lsof -i :80
# or
sudo netstat -tlnp | grep :80

# Find docker container using the port
docker ps --filter "publish=80"
```

---

### Problem: Volume permissions

```
Error: EACCES: permission denied, open '/app/data/file.txt'
```

The process inside the container doesn't have permission to write to the volume.

```bash
# Check who owns the mounted path
docker compose exec app ls -la /app/data

# Fix: use --chown in COPY or set permissions explicitly
# In Dockerfile:
RUN mkdir -p /app/data && chown nodeuser:nodejs /app/data
USER nodeuser
```

---

### Problem: Can't find a file (COPY didn't work)

```bash
# Shell into container and check what's there
docker compose exec app sh
ls -la /app
find /app -name "*.js"

# Check if .dockerignore excluded it
cat .dockerignore

# Rebuild from scratch
docker compose build --no-cache app
```

---

### Problem: Changes not reflected (stale image)

You changed code but the container still runs the old version.

```bash
# Force rebuild
docker compose up --build -d

# Or more aggressively:
docker compose down
docker compose build --no-cache
docker compose up -d
```

---

## Debugging Network Connectivity

```bash
# From inside app container, test if db is reachable
docker compose exec app sh
# Inside:
ping db                  # ICMP ping (if available)
nc -z db 5432            # test TCP connection to port 5432
wget -qO- http://db:5432 # HTTP test (will fail but proves connectivity)

# Check which networks a container is on
docker inspect todo_app | grep -A 30 '"Networks"'

# List all containers on a network
docker network inspect docker-project_backend_network
```

---

## Debugging Resource Issues

```bash
# Live CPU and memory usage
docker stats

# Formatted output
docker stats --format "table {{.Name}}\t{{.CPUPerc}}\t{{.MemUsage}}\t{{.MemPerc}}"

# See what's using disk space
docker system df
docker system df -v    # verbose (per image/container/volume)
```

---

## The Nuclear Option (Reset Everything)

When you're completely stuck and want to start fresh:

```bash
# Stop and remove everything for this project
docker compose down -v

# Remove all images for this project
docker compose down --rmi all -v

# Even more nuclear (removes ALL Docker data on your system)
docker system prune -a --volumes
# ⚠️  This affects ALL Docker projects, not just this one
```

→ **Next: [14 — Production Checklist](./14-production-checklist.md)**
