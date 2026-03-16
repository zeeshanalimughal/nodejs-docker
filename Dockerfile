# ════════════════════════════════════════════════════════
# STAGE 1: Builder
# Install ALL dependencies (including devDependencies)
# ════════════════════════════════════════════════════════
FROM node:18-alpine AS builder

# Set working directory
WORKDIR /app

# Copy ONLY dependency files first (cache optimization trick)
# If package.json hasn't changed, Docker reuses the cached npm install layer
COPY package*.json ./

# Install all dependencies including dev ones
RUN npm ci --only=production

# ════════════════════════════════════════════════════════
# STAGE 2: Production
# Only copies what's needed to run — no dev tools, no bloat
# ════════════════════════════════════════════════════════
FROM node:18-alpine AS production

# Install dumb-init for proper signal handling in containers
# Without this, Node.js doesn't receive SIGTERM properly and can't gracefully shut down
RUN apk add --no-cache dumb-init

# Create a non-root user for security
# Running as root in a container is a security risk
RUN addgroup -g 1001 -S nodejs && \
    adduser -S nodeuser -u 1001 -G nodejs

# Set working directory
WORKDIR /app

# Copy production node_modules from the builder stage
# We ONLY get the clean production dependencies — not dev ones
COPY --from=builder --chown=nodeuser:nodejs /app/node_modules ./node_modules

# Copy application source code
COPY --chown=nodeuser:nodejs src/ ./src/
COPY --chown=nodeuser:nodejs package.json ./

# Switch to non-root user
USER nodeuser

# Document the port (does NOT actually publish it)
EXPOSE 3000

# Health check: Docker will poll this every 30s
# If it fails 3 times, the container is marked "unhealthy"
HEALTHCHECK --interval=30s --timeout=3s --start-period=10s --retries=3 \
  CMD wget -qO- http://localhost:3000/health || exit 1

# Use dumb-init as the entry point so signals are handled properly
# This ensures graceful shutdown works
ENTRYPOINT ["dumb-init", "--"]

# Start the app
CMD ["node", "src/index.js"]
