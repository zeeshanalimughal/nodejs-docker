# Docker Todo API — Production-Ready Stack

A production-grade REST API built with **Node.js + PostgreSQL + Nginx**, fully containerized with Docker Compose.

## Architecture

```
  Internet
     │
     ▼
  ┌──────────────────────────────┐
  │  Nginx (port 80)             │  ← Only public entry point
  │  Rate limiting, compression  │    Security headers
  └──────────────┬───────────────┘
                 │ frontend_network
                 ▼
  ┌──────────────────────────────┐
  │  Node.js App (port 3000)     │  ← Never exposed to internet
  │  Express, REST API           │    Helmet, CORS, logging
  └──────────────┬───────────────┘
                 │ backend_network
                 ▼
  ┌──────────────────────────────┐
  │  PostgreSQL (port 5432)      │  ← Never exposed to internet
  │  Persistent named volume     │    Auto-initialized with schema
  └──────────────────────────────┘
```

## Quick Start

### 1. Clone and configure
```bash
git clone <this-repo>
cd docker-project
cp .env.example .env
# Edit .env with your values
```

### 2. Start (development — with hot reload)
```bash
docker compose up
# or
make dev
```

### 3. Start (production — background)
```bash
docker compose -f docker-compose.yml up -d
# or
make prod
```

### 4. Test the API
```bash
# Health check
curl http://localhost/health

# Get all tasks
curl http://localhost/api/tasks

# Create a task
curl -X POST http://localhost/api/tasks \
  -H "Content-Type: application/json" \
  -d '{"title": "My first task", "description": "Hello Docker!"}'

# Mark as complete (replace 1 with actual task id)
curl -X PATCH http://localhost/api/tasks/1 \
  -H "Content-Type: application/json" \
  -d '{"completed": true}'

# Delete a task
curl -X DELETE http://localhost/api/tasks/1
```

## API Endpoints

| Method | URL | Description |
|--------|-----|-------------|
| GET | `/health` | Health check (DB connectivity) |
| GET | `/api/tasks` | Get all tasks |
| POST | `/api/tasks` | Create a task |
| PATCH | `/api/tasks/:id` | Update task (e.g., mark complete) |
| DELETE | `/api/tasks/:id` | Delete a task |

## Useful Commands

```bash
make help          # Show all commands
make logs          # Follow all container logs
make ps            # Check container health status
make shell-app     # Shell into Node.js container
make shell-db      # psql into PostgreSQL container
make rebuild       # Rebuild images after code changes
make clean         # ⚠️  Delete everything including DB data
```

## Project Structure

```
.
├── Dockerfile                  ← Multi-stage Node.js build
├── docker-compose.yml          ← Production services definition
├── docker-compose.override.yml ← Dev overrides (hot reload, exposed ports)
├── .env.example                ← Environment variable template
├── .dockerignore               ← Excludes files from Docker build context
├── Makefile                    ← Shortcuts for common commands
├── package.json
├── src/
│   └── index.js               ← Node.js Express API
├── nginx/
│   └── nginx.conf             ← Nginx reverse proxy config
└── postgres-init/
    └── 01-init.sql            ← Schema + seed data (runs on first start)
```

## Production Checklist

- [x] Multi-stage Dockerfile (small, no dev tools in prod)
- [x] Non-root user inside containers
- [x] No secrets in images (loaded via .env)
- [x] Health checks on all services
- [x] `depends_on` with `condition: service_healthy`
- [x] Graceful shutdown with dumb-init + SIGTERM handler
- [x] DB port not exposed to the internet
- [x] Network isolation (frontend / backend networks)
- [x] Resource limits (CPU + memory)
- [x] Nginx rate limiting + security headers
- [x] Gzip compression enabled
- [x] Named volumes for data persistence
- [x] .dockerignore to keep images lean
- [ ] HTTPS / SSL (add Certbot + Let's Encrypt in prod)
- [ ] Log aggregation (add ELK / Loki)
- [ ] Backup strategy for postgres_data volume
