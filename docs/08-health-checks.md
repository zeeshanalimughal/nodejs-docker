# 08 — Health Checks and Startup Ordering

## The Problem

Containers start fast, but the **process inside** takes time to be ready.

A PostgreSQL container might start in 200ms, but the actual Postgres database
engine takes 2-3 seconds to initialize. If your Node.js app starts and tries
to connect in that gap — connection refused. App crashes. Bad experience.

Health checks and `depends_on` solve this properly.

---

## Defining a Health Check

```yaml
# In docker-compose.yml
services:
  db:
    healthcheck:
      test: ["CMD-SHELL", "pg_isready -U ${DB_USER} -d ${DB_NAME}"]
      interval: 10s      # check every 10 seconds
      timeout: 5s        # fail if no response in 5 seconds  
      retries: 5         # mark unhealthy after 5 consecutive failures
      start_period: 30s  # don't count failures in first 30 seconds
```

**The `start_period`:** Critical for slow-starting services. Postgres needs ~5s,
a Java Spring app might need 30-60s. During `start_period`, failures don't count
toward the retry limit. Container state is `starting`, not `unhealthy`.

**States:**
```
Container starts
    │
    └→ "starting" (start_period is running, failures don't count)
         │
         ├→ "healthy" (check passed)
         │
         └→ "unhealthy" (failed retries times after start_period)
```

---

## Health Check Commands

```yaml
# PostgreSQL: can it accept connections?
test: ["CMD-SHELL", "pg_isready -U myuser -d mydb"]

# HTTP endpoint: does it return 200?
test: ["CMD-SHELL", "curl -f http://localhost:3000/health || exit 1"]
test: ["CMD", "wget", "-qO-", "http://localhost:3000/health"]

# Redis: is it responding?
test: ["CMD", "redis-cli", "ping"]

# MongoDB: is it responding?
test: ["CMD-SHELL", "mongosh --eval 'db.runCommand({ ping: 1 })'"]

# Custom script
test: ["CMD-SHELL", "/scripts/healthcheck.sh"]
```

---

## The Node.js Health Endpoint

```javascript
// src/index.js — health check endpoint
app.get('/health', async (req, res) => {
  try {
    // Check database connectivity
    await pool.query('SELECT 1');
    
    res.json({
      status: 'healthy',
      timestamp: new Date().toISOString(),
      uptime: process.uptime(),    // seconds since process started
      database: 'connected',
    });
  } catch (err) {
    // Return 503 Service Unavailable if DB is down
    res.status(503).json({
      status: 'unhealthy',
      database: 'disconnected',
      error: err.message,
    });
  }
});
```

This endpoint:
1. Checks that the Node.js process is alive (by responding at all)
2. Checks that the database connection is working
3. Returns HTTP 200 if healthy, 503 if not
4. Returns structured JSON for monitoring systems

The Dockerfile uses this for its HEALTHCHECK:
```dockerfile
HEALTHCHECK --interval=30s --timeout=3s --start-period=10s --retries=3 \
  CMD wget -qO- http://localhost:3000/health || exit 1
```

---

## depends_on with Health Checks

```yaml
services:
  db:
    image: postgres:15-alpine
    healthcheck:
      test: ["CMD-SHELL", "pg_isready -U ${DB_USER} -d ${DB_NAME}"]
      interval: 10s
      timeout: 5s
      retries: 5
      start_period: 30s

  app:
    build: .
    depends_on:
      db:
        condition: service_healthy   # wait until DB health check passes
    healthcheck:
      test: ["CMD", "wget", "-qO-", "http://localhost:3000/health"]
      interval: 30s
      timeout: 5s
      retries: 3
      start_period: 15s

  nginx:
    image: nginx:alpine
    depends_on:
      app:
        condition: service_healthy   # wait until app health check passes
```

**Startup sequence:**
1. `db` container starts → enters `starting` state
2. Health check runs until `db` is `healthy` (~10-30 seconds)
3. `app` container starts (because `db` is healthy now)
4. `app` health check runs until `app` is `healthy` (~15-30 seconds)
5. `nginx` container starts (because `app` is healthy now)

Without health checks, all three would start simultaneously and `app` would
fail because `db` isn't ready yet.

---

## Checking Health Status

```bash
# See health status in docker compose ps
docker compose ps
# NAME         IMAGE       STATUS
# todo_db      postgres    Up (healthy)
# todo_app     node-app    Up (healthy)
# todo_nginx   nginx       Up (healthy)

# See health check history
docker inspect todo_db | python3 -m json.tool | grep -A 30 '"Health"'

# Watch health status change in real time
watch -n 2 docker compose ps
```

→ **Next: [09 — Security](./09-security.md)**
