# 07 — Environment Variables and Secrets

## Why Environment Variables?

Config that changes between environments (dev, staging, prod) should NEVER
be hardcoded. This includes:
- Database credentials
- API keys
- Feature flags
- Port numbers
- Log levels

The **12-Factor App** methodology calls this "storing config in the environment."
It means your Docker image is the same binary in every environment — only the
config injected at runtime differs.

---

## The .env File

Create a `.env` file in the same directory as `docker-compose.yml`:

```env
# .env (never commit this to git!)
DB_USER=myappuser
DB_PASSWORD=SuperSecretPassword123!
DB_NAME=myappdb
NODE_ENV=production
PORT=3000
```

Docker Compose automatically reads `.env` and makes its variables available
for substitution in `docker-compose.yml`:

```yaml
environment:
  POSTGRES_USER:     ${DB_USER}       # reads from .env
  POSTGRES_PASSWORD: ${DB_PASSWORD}   # reads from .env
  POSTGRES_DB:       ${DB_NAME}       # reads from .env
```

**The `.env.example` pattern:**
```
.env          ← real values, in .gitignore, NEVER committed
.env.example  ← template with fake/example values, committed to git
```

New team members: `cp .env.example .env` and fill in real values.

---

## Variable Substitution in docker-compose.yml

```yaml
# Basic substitution
DATABASE_URL: postgres://${DB_USER}:${DB_PASSWORD}@db:5432/${DB_NAME}

# With default value (use "default" if DB_PORT not set)
PORT: ${DB_PORT:-5432}

# Required variable (error if not set)
API_KEY: ${API_KEY:?API_KEY must be set in .env}
```

---

## Accessing Variables in Node.js

```javascript
// src/index.js
const port = process.env.PORT || 3000;
const dbUrl = process.env.DATABASE_URL;

// Never fall back to a hardcoded secret
const pool = new Pool({
  connectionString: process.env.DATABASE_URL,
  // If DATABASE_URL is not set, this will fail clearly — good!
});
```

---

## Security Rules

**Rule 1: Never put secrets in a Dockerfile**
```dockerfile
# BAD — secret is baked into the image layer forever
ENV DB_PASSWORD=mysecret

# GOOD — inject at runtime via docker-compose.yml / .env
```

Anyone who pulls your image can run `docker inspect` and see all ENV values.

**Rule 2: Never commit `.env` to git**
```
# .gitignore
.env
.env.local
.env.*.local
```

If you accidentally committed `.env`, the secret is in git history forever.
Rotate the credential immediately.

**Rule 3: Use different values in each environment**
```
.env.development  → db_password=localdev123
.env.staging      → db_password=Stag1ng$ecret!
.env.production   → db_password=Pr0d$3cr3t!!!  (from secrets manager)
```

---

## Production: Secrets Managers

For real production, `.env` files on the server are still a risk.
Use a dedicated secrets manager:

- **AWS Secrets Manager** — secrets stored in AWS, injected at deploy time
- **HashiCorp Vault** — self-hosted, powerful, complex
- **Doppler** — simple SaaS secrets manager, great DX
- **Docker Secrets** (Swarm mode) — built into Docker Swarm
- **Kubernetes Secrets** — when running on Kubernetes

The pattern is the same: your app reads `process.env.DB_PASSWORD`.
The platform is responsible for injecting the right value.

→ **Next: [08 — Health Checks](./08-health-checks.md)**
