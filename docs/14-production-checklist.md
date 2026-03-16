# 14 — Production Checklist

Before deploying to production, verify every item below.
Each item links to the doc where it's explained in detail.

---

## Image & Build

- [ ] **Specific image tags** — no `:latest` anywhere (doc 02, 09)
  ```dockerfile
  FROM node:18.19.0-alpine3.19    ✓
  FROM node:latest                ✗
  ```

- [ ] **Multi-stage build** — production image has no dev tools (doc 10)
  ```dockerfile
  FROM node:18-alpine AS builder
  ...
  FROM node:18-alpine AS production
  COPY --from=builder ...
  ```

- [ ] **Non-root user** — container process runs as non-root (doc 09)
  ```dockerfile
  USER nodeuser    ← must appear before CMD/ENTRYPOINT
  ```

- [ ] **dumb-init or tini** — proper PID 1 signal handling (doc 03)
  ```dockerfile
  RUN apk add --no-cache dumb-init
  ENTRYPOINT ["dumb-init", "--"]
  ```

- [ ] **.dockerignore exists** — prevents secrets/bloat from entering image (doc 03)
  ```
  .env
  node_modules/
  .git/
  ```

- [ ] **Image scanned for CVEs** — run `docker scout cves` or `trivy image`

---

## Configuration & Secrets

- [ ] **No secrets in Dockerfile** — no hardcoded passwords or API keys (doc 07, 09)

- [ ] **.env not committed to git** — check `.gitignore` includes `.env` (doc 07)

- [ ] **.env.example committed** — template with fake values for onboarding (doc 07)

- [ ] **All required env vars documented** — team knows what to fill in

- [ ] **Different secrets per environment** — dev, staging, prod use different passwords

---

## docker-compose.yml

- [ ] **Health checks defined** on all services (doc 08)
  ```yaml
  healthcheck:
    test: [...]
    interval: 30s
    timeout: 5s
    retries: 3
    start_period: 30s
  ```

- [ ] **depends_on uses service_healthy** — not just `service_started` (doc 08)
  ```yaml
  depends_on:
    db:
      condition: service_healthy   ✓
  ```

- [ ] **restart: unless-stopped** on all long-running services (doc 04)

- [ ] **Resource limits set** — CPU and memory limits defined (doc 04, 09)
  ```yaml
  deploy:
    resources:
      limits:
        cpus: '0.5'
        memory: 256M
  ```

- [ ] **Named volumes declared** for all stateful data (doc 06)
  ```yaml
  volumes:
    postgres_data:   ← declared at top level
  ```

- [ ] **Database port NOT exposed** — only accessible within Docker network (doc 05, 09)

- [ ] **App port NOT exposed** — only Nginx reaches it (doc 05, 09)

- [ ] **Network isolation** — separate frontend/backend networks (doc 05, 09)

---

## Nginx

- [ ] **Security headers configured** (doc 11)
  ```nginx
  add_header X-Frame-Options "SAMEORIGIN" always;
  add_header X-Content-Type-Options "nosniff" always;
  server_tokens off;
  ```

- [ ] **Rate limiting configured** on API routes (doc 11)
  ```nginx
  limit_req_zone $binary_remote_addr zone=api_limit:10m rate=10r/s;
  ```

- [ ] **Gzip compression enabled** (doc 11)

- [ ] **Client body size limited** (doc 11)
  ```nginx
  client_max_body_size 10M;
  ```

- [ ] **HTTPS configured** — SSL certificate, redirect HTTP → HTTPS (doc 11)

---

## Application (Node.js)

- [ ] **Graceful shutdown handler** — handles SIGTERM properly (doc 03)
  ```javascript
  process.on('SIGTERM', async () => {
    server.close(() => { pool.end(); process.exit(0); });
  });
  ```

- [ ] **Health endpoint returns DB status** (doc 08)
  ```javascript
  app.get('/health', async (req, res) => {
    await pool.query('SELECT 1');   // verify DB connection
    res.json({ status: 'healthy' });
  });
  ```

- [ ] **Helmet middleware** for security headers (doc 09)
  ```javascript
  app.use(helmet());
  ```

- [ ] **Connection pooling** — not creating a new DB connection per request (doc 04)
  ```javascript
  const pool = new Pool({ max: 10, ... });   ✓
  ```

- [ ] **Error handling** — all routes have try/catch, return appropriate HTTP codes

- [ ] **Input validation** — API rejects bad input with 400 (not 500)

---

## Operations

- [ ] **Logs accessible** — `docker compose logs -f` works
- [ ] **Monitoring plan** — know how you'll be alerted to failures
- [ ] **Backup plan** — how will you backup the database volume?
  ```bash
  # Manual backup
  docker compose exec db pg_dump -U myuser mydb > backup.sql
  
  # Automate with cron or CI
  ```
- [ ] **Restore tested** — you've actually restored from a backup
- [ ] **Deployment process documented** — how do you deploy updates?
  ```bash
  git pull
  docker compose build --no-cache
  docker compose up -d
  # Or with zero-downtime: use docker swarm or k8s
  ```

---

## Quick Pre-Deploy Checklist

Run this before every deployment:

```bash
# 1. Check all containers are healthy
docker compose ps

# 2. Check logs for errors
docker compose logs --tail=50

# 3. Test the health endpoint
curl http://localhost/health

# 4. Test the API
curl http://localhost/api/tasks

# 5. Verify environment variables are set
docker compose exec app env | grep -E "NODE_ENV|DATABASE|PORT"

# 6. Check disk usage isn't growing uncontrolled
docker system df
```

---

## Congratulations!

If all items above are checked, your Docker setup is production-ready.

**What to learn next:**
- **Docker Swarm** — built-in container orchestration, scale across multiple servers
- **Kubernetes** — industry standard for large-scale container orchestration
- **CI/CD** — auto-build and deploy on `git push` (GitHub Actions, GitLab CI)
- **Monitoring** — Prometheus + Grafana for metrics, Loki for logs
- **Backup automation** — scheduled pg_dump + upload to S3
- **Zero-downtime deploys** — rolling updates without taking down the app

You've built a solid foundation. The same patterns here scale to handling
millions of requests with a proper orchestration platform on top.
