# 05 — Docker Networking

## How Containers Find Each Other

When containers run on the same Docker network, they can reach each other
using the **service name** (in Compose) or **container name** as a hostname.

Docker runs an internal DNS server. When your Node.js app connects to
`postgres://db:5432/mydb`, Docker's DNS resolves `db` to the IP address
of the `db` container — automatically. No hardcoded IPs needed.

```
Node.js app: "connect to db:5432"
                     ↓
Docker DNS:  resolves "db" → 172.18.0.2
                     ↓
PostgreSQL:  accepts connection on 172.18.0.2:5432
```

---

## Network Types

### Bridge (Default)

Creates an isolated private network on the host. Containers on the same bridge
network can communicate. External traffic must go through port mapping (`-p`).

```yaml
networks:
  my-network:
    driver: bridge    # this is the default
```

This is what you'll use 99% of the time.

### Host

Container shares the host machine's network stack. No isolation.
Container port 3000 IS host port 3000 — no mapping needed.

```bash
docker run --network host my-app
# App on port 3000 is immediately accessible as localhost:3000
```

Use for: performance-critical scenarios, when you need low-latency networking.
Avoid for: anything multi-tenant or security-sensitive.

### None

Container has no network access at all.

```bash
docker run --network none my-app
```

Use for: batch processing jobs, security-sensitive workloads, offline tasks.

---

## This Project's Network Architecture

```
                        Internet
                           │
                     port 80 published
                           │
                   ┌───────▼────────┐
                   │     nginx      │
                   │  (port 80)     │
                   └───────┬────────┘
                           │ frontend_network
                           │ (nginx can reach app)
                   ┌───────▼────────┐
                   │   Node.js app  │
                   │  (port 3000)   │
                   └───────┬────────┘
                           │ backend_network
                           │ (app can reach db)
                   ┌───────▼────────┐
                   │  PostgreSQL    │
                   │  (port 5432)   │
                   └────────────────┘
```

**Key security property:**
- `nginx` is on `frontend_network` only → cannot reach `db`
- `app` is on both networks → bridge between the two tiers
- `db` is on `backend_network` only → completely hidden from internet
- Even if `nginx` is compromised, it has no path to `db`

---

## Port Publishing vs Container Ports

There's an important difference:

**Container port**: the port a service listens on INSIDE the container.
This is defined by the app and documented with `EXPOSE` in Dockerfile.

**Published port**: the port on YOUR host machine that maps to the container port.
This is defined with `-p` flag or `ports:` in docker-compose.yml.

```yaml
ports:
  - "8080:3000"
#    │     └── Container port: what Node.js listens on
#    └──────── Host port: what you access on your machine
```

You access the app at `localhost:8080`, but inside the container it's port 3000.

**Containers on the same network talk via container ports, not published ports.**

```yaml
# nginx config connects to app:3000 (container port)
upstream nodejs_backend {
  server app:3000;    # ← container port, not published port
}

# Even if app is published as 8080:3000,
# nginx inside Docker uses 3000 (the container port)
```

---

## Practical Networking Examples

### Connecting two containers (manual)

```bash
# Create a network
docker network create my-network

# Run postgres on the network
docker run -d \
  --name my-postgres \
  --network my-network \
  -e POSTGRES_PASSWORD=secret \
  postgres:15-alpine

# Run your app on the same network
docker run -d \
  --name my-app \
  --network my-network \
  -e DATABASE_URL=postgres://postgres:secret@my-postgres:5432/postgres \
  my-node-app

# my-app can reach my-postgres using hostname "my-postgres"
```

### Connecting two containers (Compose — the right way)

Compose creates a default network and all services join it automatically.
No manual network creation needed:

```yaml
# No network config needed — Compose handles it
services:
  db:
    image: postgres:15-alpine
  app:
    environment:
      DATABASE_URL: postgres://postgres:secret@db:5432/postgres
    # "db" works as hostname automatically
```

### Inspecting networks

```bash
# List all Docker networks
docker network ls

# See which containers are on a network and their IPs
docker network inspect docker-project_backend_network

# See what network a container is on
docker inspect todo_app | grep -A 20 '"Networks"'
```

---

## DNS Resolution Inside Containers

```bash
# Open a shell in the app container
docker compose exec app sh

# Test DNS resolution
nslookup db        # should resolve to db container's IP
ping db            # test connectivity (if ping is installed)
curl http://nginx  # can app reach nginx? (on same network: yes)
```

---

## Exposing Services Safely

**Development (expose everything for debugging):**
```yaml
services:
  db:
    ports:
      - "5432:5432"    # connect with TablePlus/DBeaver on localhost:5432
  app:
    ports:
      - "3000:3000"    # test API directly on localhost:3000
```

**Production (expose only what needs to be public):**
```yaml
services:
  nginx:
    ports:
      - "80:80"      # only the front door is public
  db:
    # NO ports — unreachable from outside
  app:
    # NO ports — unreachable from outside
```

**Bind to localhost only (reachable from the server but not the network):**
```yaml
ports:
  - "127.0.0.1:5432:5432"   # only accessible from the server itself
```

This is useful for admin tools — your monitoring agent on the same server can
reach the database, but nothing from the internet can.

→ **Next: [06 — Volumes and Data](./06-volumes-and-data.md)**
