# 09 — Docker Security

## Security Mindset

Security in Docker is about **reducing attack surface** and **limiting blast radius**.

- **Attack surface:** How many ways can an attacker get in?
- **Blast radius:** If they DO get in, how much damage can they do?

Every security measure reduces one or both.

---

## 1. Run as Non-Root User

By default, processes in containers run as `root` (UID 0).

**The risk:** If an attacker exploits your app (e.g., via a dependency vulnerability),
they control a root process. In the worst case (container escape), they have
root access on your HOST machine.

**The fix:** Create a dedicated user and switch to it.

```dockerfile
# Create a group and user with specific IDs
RUN addgroup -g 1001 -S nodejs && \
    adduser -S nodeuser -u 1001 -G nodejs

# Give the user ownership of needed files
COPY --chown=nodeuser:nodejs src/ ./src/
COPY --chown=nodeuser:nodejs package.json ./

# Switch to non-root user
USER nodeuser

# All subsequent instructions and CMD run as nodeuser
CMD ["node", "src/index.js"]
```

Verify it's working:
```bash
docker compose exec app whoami
# nodeuser   ← good, not root
```

---

## 2. Keep Images Small

Smaller images = fewer packages = fewer potential vulnerabilities.

```
ubuntu:22.04            → ~77MB  (full OS, lots of packages)
debian:bookworm-slim    → ~75MB  (stripped Debian)
node:18-alpine          → ~110MB (Alpine + Node.js)
node:18-slim            → ~240MB (slim Debian + Node.js)
```

Alpine is preferred because:
- ~5MB base (vs ~77MB Ubuntu)
- Only essential packages installed
- Fewer CVEs (Common Vulnerabilities and Exposures)

**Remove build tools from final image** using multi-stage builds (see doc 10).
Your production image should only have what's needed to RUN, not to BUILD.

---

## 3. Never Put Secrets in Images

```dockerfile
# BAD — secret is in image history forever
ENV DB_PASSWORD=supersecret
RUN echo "password is $DB_PASSWORD" >> /etc/config

# GOOD — no secrets in image, injected at runtime
# (from .env file or secrets manager)
```

Even if you delete the ENV in a later layer, Docker's layer history preserves it:
```bash
docker history my-image    # shows every layer, including deleted ENVs
```

**If you accidentally put a secret in an image:**
1. Rotate the credential immediately — assume it's compromised
2. Delete the image
3. Delete the image from any registry you pushed it to
4. Check if the image was pulled by anyone

---

## 4. Use .dockerignore

Prevents sensitive files from being accidentally copied into images:

```
# .dockerignore
.env              # credentials
.env.*            # all env files
.git/             # git history (could contain past secrets)
*.pem             # SSL keys
*.key             # private keys
id_rsa            # SSH keys
```

Without `.dockerignore`, a careless `COPY . .` could embed secrets into
the image and push them to Docker Hub.

---

## 5. Network Isolation

Use separate networks so services can only reach what they need:

```yaml
networks:
  frontend_network:   # nginx ↔ app
  backend_network:    # app ↔ db

services:
  nginx:
    networks: [frontend_network]         # can only reach: app
  app:
    networks: [frontend_network, backend_network]   # can reach: nginx, db
  db:
    networks: [backend_network]          # can only reach: app
```

Even if nginx is fully compromised, it has zero network path to the database.

---

## 6. Don't Expose Unnecessary Ports

```yaml
# Development (expose ports for debugging tools)
services:
  db:
    ports:
      - "5432:5432"   # allows TablePlus/DBeaver to connect

# Production (never expose database publicly)
services:
  db:
    # NO ports section — unreachable from outside Docker network
```

In production, only `nginx` should have published ports.

---

## 7. Use Read-Only Volumes

For config files mounted as volumes, add `:ro`:

```yaml
volumes:
  - ./nginx.conf:/etc/nginx/nginx.conf:ro    # nginx can read, not write
  - ./src:/app/src:ro                        # app can read src, not write
```

If nginx is compromised, it can't modify its own config file.

---

## 8. Set Resource Limits

Without limits, one compromised/buggy container can consume all host resources,
taking down everything else. This is a denial-of-service risk.

```yaml
deploy:
  resources:
    limits:
      cpus: '0.5'    # max 50% of one CPU
      memory: 256M   # max 256 MB RAM
```

---

## 9. Use Specific Image Tags

```dockerfile
# BAD — "latest" changes unpredictably, could introduce vulnerabilities
FROM node:latest
FROM postgres:latest

# GOOD — pinned to exact version, reproducible
FROM node:18.19.0-alpine3.19
FROM postgres:15.4-alpine3.18
```

When you use `latest`, a routine `docker pull` could silently pull a new
version with breaking changes or new vulnerabilities.

---

## 10. Scan Images for Vulnerabilities

```bash
# Built into Docker Desktop — scan for known CVEs
docker scout cves my-app

# Or use Trivy (free, open source)
# Install: https://trivy.dev
trivy image my-app

# Example output:
# ┌──────────────────┬──────────────┬──────────┐
# │    Library       │  Vulnerability│ Severity │
# ├──────────────────┼──────────────┼──────────┤
# │ openssl          │ CVE-2023-xxx │ CRITICAL │
# └──────────────────┴──────────────┴──────────┘
```

Run this in your CI/CD pipeline to catch vulnerabilities before they reach production.

---

## 11. Nginx Security Headers (in nginx.conf)

```nginx
# Prevent browsers from rendering page in iframe (clickjacking)
add_header X-Frame-Options "SAMEORIGIN" always;

# Prevent MIME type sniffing attacks
add_header X-Content-Type-Options "nosniff" always;

# Enable browser's XSS filter (legacy browsers)
add_header X-XSS-Protection "1; mode=block" always;

# Hide Nginx version (attackers can't target version-specific exploits)
server_tokens off;
```

---

## 12. Express Security Middleware

In `src/index.js`, Helmet sets 14 security-related HTTP headers automatically:

```javascript
const helmet = require('helmet');
app.use(helmet());
// Sets: Content-Security-Policy, X-DNS-Prefetch-Control,
//       X-Frame-Options, X-Permitted-Cross-Domain-Policies,
//       X-Download-Options, X-Content-Type-Options, and more
```

---

## Security Checklist for This Project

- [x] Non-root user in container
- [x] Alpine base image (minimal surface)
- [x] Multi-stage build (no build tools in prod)
- [x] No secrets in Dockerfile
- [x] .env file with .gitignore
- [x] .dockerignore prevents secret files from entering image
- [x] Network isolation (two separate networks)
- [x] Database port not exposed
- [x] App port not exposed (only nginx is public)
- [x] Read-only volume mounts for config files
- [x] Resource limits defined
- [x] Specific image tags (alpine variants)
- [x] Nginx security headers
- [x] Express Helmet middleware
- [x] Rate limiting in Nginx

→ **Next: [10 — Multi-Stage Builds](./10-multi-stage-builds.md)**
