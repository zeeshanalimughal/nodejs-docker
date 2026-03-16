# Docker Learning Documentation
# Complete Guide — Scratch to Production

This folder contains detailed documentation for every concept used in this project.
Each file is a standalone deep-dive. Read them in order, or jump to what you need.

---

## Reading Order

| # | File | What You Learn |
|---|------|----------------|
| 01 | `01-what-is-docker.md` | What Docker is, why it exists, containers vs VMs |
| 02 | `02-images-and-layers.md` | How images are built, layers, caching, the registry |
| 03 | `03-dockerfile-deep-dive.md` | Every Dockerfile instruction with real examples |
| 04 | `04-docker-compose-deep-dive.md` | Every docker-compose.yml field explained |
| 05 | `05-networking.md` | How containers talk to each other, DNS, isolation |
| 06 | `06-volumes-and-data.md` | Data persistence, named volumes, bind mounts |
| 07 | `07-environment-variables.md` | Secrets, .env files, best practices |
| 08 | `08-health-checks.md` | Health checks, depends_on, startup ordering |
| 09 | `09-security.md` | Non-root users, least privilege, attack surface |
| 10 | `10-multi-stage-builds.md` | Smaller images, build stages, production optimization |
| 11 | `11-nginx-reverse-proxy.md` | Nginx config, rate limiting, compression, headers |
| 12 | `12-common-commands.md` | Every Docker command you'll actually use |
| 13 | `13-debugging.md` | How to debug containers when things go wrong |
| 14 | `14-production-checklist.md` | Everything to verify before going live |

---

## How This Project Uses Each Concept

```
docker-compose.yml          → docs 04, 05, 06, 07, 08
Dockerfile                  → docs 03, 09, 10
nginx/nginx.conf            → doc 11
postgres-init/01-init.sql   → doc 06
.env.example                → doc 07
.dockerignore               → doc 03
Makefile                    → doc 12
```

---

## Quick Reference

```bash
# Start dev (hot reload)
docker compose up

# Start prod (background, no override)
docker compose -f docker-compose.yml up -d

# See what's running + health
docker compose ps

# Follow logs
docker compose logs -f

# Shell into app container
docker compose exec app sh

# Shell into database
docker compose exec db psql -U $DB_USER -d $DB_NAME

# Stop everything
docker compose down

# Stop + delete all data (careful!)
docker compose down -v
```
