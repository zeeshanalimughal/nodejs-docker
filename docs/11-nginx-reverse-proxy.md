# 11 — Nginx as a Reverse Proxy

## What is a Reverse Proxy?

A **forward proxy** sits in front of clients (e.g., VPN, company proxy).
A **reverse proxy** sits in front of servers.

```
Without reverse proxy:
Browser → Node.js (port 3000)    ← exposed directly to internet

With reverse proxy:
Browser → Nginx (port 80) → Node.js (port 3000, NOT exposed)
```

Nginx handles:
- **SSL/TLS termination** — HTTPS decryption before passing to Node
- **Rate limiting** — block excessive requests
- **Compression** — gzip responses before sending to browser
- **Security headers** — add headers Node doesn't set
- **Load balancing** — distribute traffic across multiple Node instances
- **Static files** — serve CSS/JS/images without hitting Node
- **Caching** — cache responses, reduce load on Node

Node.js never sees raw internet traffic. Nginx is the shield.

---

## The Upstream Block

```nginx
upstream nodejs_backend {
    server app:3000;   # "app" = service name in docker-compose.yml
                       # Docker DNS resolves "app" to container IP
    keepalive 32;      # Keep 32 persistent connections to Node.js
}
```

`app:3000` — Docker's internal DNS resolves `app` to the Node.js container's IP.
The Node.js container is NOT exposed on any host port; only Nginx can reach it
via the Docker network.

**Load balancing** (if you scale with `docker compose up --scale app=3`):
```nginx
upstream nodejs_backend {
    server app:3000;
    # Docker DNS automatically round-robins to all "app" container instances
    # No changes needed here — Docker handles it
}
```

---

## Every nginx.conf Section Explained

### Worker processes

```nginx
worker_processes auto;
```

Nginx uses a master process + worker processes. `auto` = one worker per CPU core.
Each worker handles thousands of connections. With 4 CPU cores, you get 4 workers.

### Events block

```nginx
events {
    worker_connections 1024;
}
```

Max simultaneous connections per worker. `4 workers × 1024 = 4096 max connections`.

### HTTP performance settings

```nginx
sendfile on;          # Use OS-level file transfer (faster than read+write)
tcp_nopush on;        # Batch TCP packets (better throughput)
tcp_nodelay on;       # Send packets immediately (lower latency for small data)
keepalive_timeout 65; # Keep client connections open for 65 seconds
```

### Gzip compression

```nginx
gzip on;
gzip_vary on;          # Tell CDNs that response varies by Accept-Encoding
gzip_min_length 1024;  # Don't compress tiny responses (overhead not worth it)
gzip_types text/plain text/css application/json application/javascript;
```

Gzip reduces JSON response size by ~70-80%. A 100KB response becomes ~20KB.
Huge win for API-heavy apps.

### Rate limiting

```nginx
# Define a rate limit zone:
# "$binary_remote_addr" = per IP address
# zone=api_limit:10m = store IPs in 10MB of memory
# rate=10r/s = allow 10 requests per second per IP
limit_req_zone $binary_remote_addr zone=api_limit:10m rate=10r/s;

# Apply the limit to a location:
location /api/ {
    limit_req zone=api_limit burst=20 nodelay;
    # burst=20: allow up to 20 queued requests above the rate
    # nodelay: return 429 immediately (don't make clients wait)
}
```

Without rate limiting, a bot can hammer your API with thousands of requests/second,
overloading your Node.js app and database.

### Security headers

```nginx
add_header X-Frame-Options "SAMEORIGIN" always;
# Prevent your site from being embedded in an iframe on another site (clickjacking)

add_header X-Content-Type-Options "nosniff" always;
# Prevent browser from guessing content type (MIME sniffing attacks)

add_header X-XSS-Protection "1; mode=block" always;
# Tell older browsers to block detected XSS attacks

server_tokens off;
# Hide "nginx/1.25.3" from error pages and Server header
# Attackers can't target version-specific exploits
```

### Client limits

```nginx
client_max_body_size 10M;      # Reject request bodies over 10MB (upload protection)
client_body_timeout 12;        # If client stops sending body for 12s, drop connection
client_header_timeout 12;      # Timeout for receiving headers
```

### Proxy headers

```nginx
proxy_set_header Host              $host;
# Forward the original Host header to Node.js

proxy_set_header X-Real-IP         $remote_addr;
# Forward client's real IP (otherwise Node.js sees Nginx's IP)

proxy_set_header X-Forwarded-For   $proxy_add_x_forwarded_for;
# Standard header for proxy chains. Shows: client_ip, nginx_ip

proxy_set_header X-Forwarded-Proto $scheme;
# Was the original request HTTP or HTTPS?
```

In Node.js, read the client's real IP with:
```javascript
const clientIP = req.headers['x-real-ip'] || req.connection.remoteAddress;
```

---

## Location Blocks

```nginx
# Route /api/ requests to Node.js
location /api/ {
    limit_req zone=api_limit burst=20 nodelay;
    proxy_pass http://nodejs_backend;
    proxy_set_header Host $host;
    # ...more headers...
}

# Route /health to Node.js (no rate limiting for health checks)
location /health {
    proxy_pass http://nodejs_backend;
    access_log off;    # Don't log health check hits (very noisy)
}

# Nginx's own health check (doesn't hit Node.js)
location /nginx-health {
    access_log off;
    return 200 "healthy\n";
    add_header Content-Type text/plain;
}

# Catch-all: return 404 for unknown routes
location / {
    return 404 '{"error": "Not found"}';
    add_header Content-Type application/json;
}
```

**Location matching priority:**
1. Exact match: `location = /exact`
2. Prefix match: `location /prefix/`  
3. Regex match: `location ~ \.php$`
4. Default: `location /`

---

## Adding HTTPS (Production)

For real production, you need HTTPS. Using Let's Encrypt (free):

```yaml
# docker-compose.yml additions
services:
  nginx:
    ports:
      - "80:80"
      - "443:443"    # add HTTPS port
    volumes:
      - ./nginx/nginx.conf:/etc/nginx/nginx.conf:ro
      - certbot-certs:/etc/letsencrypt      # SSL certificates
      - certbot-www:/var/www/certbot         # ACME challenge files

  certbot:
    image: certbot/certbot
    volumes:
      - certbot-certs:/etc/letsencrypt
      - certbot-www:/var/www/certbot
    command: certonly --webroot -w /var/www/certbot -d yourdomain.com

volumes:
  certbot-certs:
  certbot-www:
```

```nginx
# nginx.conf additions for HTTPS
server {
    listen 80;
    location /.well-known/acme-challenge/ {
        root /var/www/certbot;    # Let's Encrypt validation files
    }
    location / {
        return 301 https://$host$request_uri;  # redirect HTTP → HTTPS
    }
}

server {
    listen 443 ssl;
    ssl_certificate /etc/letsencrypt/live/yourdomain.com/fullchain.pem;
    ssl_certificate_key /etc/letsencrypt/live/yourdomain.com/privkey.pem;
    
    # ... rest of your config ...
}
```

→ **Next: [12 — Common Commands](./12-common-commands.md)**
