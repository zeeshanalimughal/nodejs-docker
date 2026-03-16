# ════════════════════════════════════════════════════════
# Makefile — Handy shortcuts for common Docker commands
# Usage: make <target>
# ════════════════════════════════════════════════════════

.PHONY: help dev prod down logs ps clean rebuild shell-app shell-db

# Show available commands
help:
	@echo "Available commands:"
	@echo "  make dev       - Start in development mode (with hot reload)"
	@echo "  make prod      - Start in production mode"
	@echo "  make down      - Stop all containers"
	@echo "  make logs      - Follow all logs"
	@echo "  make ps        - Show container status"
	@echo "  make clean     - Stop + remove volumes (WARNING: deletes DB data)"
	@echo "  make rebuild   - Rebuild images and restart"
	@echo "  make shell-app - Open shell inside app container"
	@echo "  make shell-db  - Open psql inside db container"

# Start in development (uses docker-compose.override.yml automatically)
dev:
	docker compose up

# Start in production (skip the override file)
prod:
	docker compose -f docker-compose.yml up -d

# Stop all containers
down:
	docker compose down

# Follow logs from all containers
logs:
	docker compose logs -f

# Show container status + health
ps:
	docker compose ps

# ⚠️  DANGEROUS: stops containers AND deletes all volumes (DB data gone!)
clean:
	docker compose down -v

# Force rebuild images and restart
rebuild:
	docker compose up --build -d

# Open a shell inside the running app container (for debugging)
shell-app:
	docker compose exec app sh

# Open psql inside the db container
shell-db:
	docker compose exec db psql -U $${DB_USER} -d $${DB_NAME}
