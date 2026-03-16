# 12 — Docker Commands Cheatsheet

## Docker Compose Commands (Use These Daily)

```bash
# ── Starting and Stopping ──────────────────────────────────────────

# Start all services (builds if image doesn't exist)
docker compose up

# Start in background (detached)
docker compose up -d

# Start a specific service only
docker compose up -d db

# Force rebuild images before starting
docker compose up --build -d

# Stop all containers (keeps volumes and data)
docker compose down

# Stop AND delete volumes (⚠️ deletes database data!)
docker compose down -v

# Stop AND remove images too
docker compose down --rmi all

# Restart a specific service
docker compose restart app

# ── Monitoring ────────────────────────────────────────────────────

# Show running containers and health status
docker compose ps

# Follow logs from all services
docker compose logs -f

# Follow logs from a specific service
docker compose logs -f app

# Show last 50 lines of logs
docker compose logs --tail=50 app

# ── Interacting with Containers ───────────────────────────────────

# Open a shell inside a running container
docker compose exec app sh          # Alpine (uses sh, not bash)
docker compose exec app bash        # Debian/Ubuntu (has bash)

# Open psql in the database container
docker compose exec db psql -U myappuser -d myappdb

# Run a one-off command (starts a new container, then removes it)
docker compose run --rm app node --version
docker compose run --rm app npm test

# ── Images ────────────────────────────────────────────────────────

# Build/rebuild images
docker compose build
docker compose build --no-cache    # force full rebuild
docker compose build app           # rebuild just one service's image

# Pull latest versions of images defined in compose file
docker compose pull

# ── Scaling ───────────────────────────────────────────────────────

# Run 3 instances of the app service
docker compose up -d --scale app=3
# Note: can't scale if container_name is set
```

---

## Raw Docker Commands

```bash
# ── Images ────────────────────────────────────────────────────────

docker images                          # list local images
docker pull nginx:alpine               # download image from Docker Hub
docker build -t my-app .               # build from Dockerfile in current dir
docker build -t my-app:1.0.0 .        # build with version tag
docker build --no-cache -t my-app .   # build without cache
docker rmi my-app                      # remove image
docker rmi my-app:1.0.0               # remove specific tag
docker image prune                     # remove dangling (untagged) images
docker image prune -a                  # remove ALL unused images

# Inspect an image
docker inspect nginx:alpine
docker history my-app                  # show layers and sizes

# ── Containers ───────────────────────────────────────────────────

docker ps                              # running containers
docker ps -a                           # all containers (including stopped)
docker ps --filter "status=unhealthy"  # filter by health status

# Run a container
docker run nginx:alpine                                    # basic run
docker run -d nginx:alpine                                 # detached (background)
docker run -d -p 8080:80 nginx:alpine                     # map port 8080 → 80
docker run -d --name my-nginx nginx:alpine                 # named container
docker run -d -e MY_VAR=hello nginx:alpine                 # set env var
docker run -d -v my-data:/data nginx:alpine                # named volume
docker run -d -v ./local:/container nginx:alpine           # bind mount
docker run --rm nginx:alpine ls /etc                       # run and auto-delete
docker run -it ubuntu:22.04 bash                           # interactive shell

# Manage containers
docker stop my-nginx                   # graceful stop (SIGTERM → wait → SIGKILL)
docker kill my-nginx                   # force stop (SIGKILL immediately)
docker start my-nginx                  # start a stopped container
docker rm my-nginx                     # delete a stopped container
docker rm -f my-nginx                  # force delete (stop + remove)

# Inspect containers
docker logs my-nginx                   # see logs
docker logs -f my-nginx                # follow logs
docker logs --tail=100 my-nginx        # last 100 lines
docker inspect my-nginx                # full JSON details
docker stats                           # live CPU/RAM usage of all containers
docker stats my-nginx                  # live stats for one container
docker top my-nginx                    # running processes inside container

# Exec into container
docker exec -it my-nginx sh            # interactive shell
docker exec my-nginx ls /etc           # run a command
docker exec my-nginx env               # see environment variables

# Copy files
docker cp my-nginx:/etc/nginx/nginx.conf ./nginx.conf  # container → host
docker cp ./file.txt my-nginx:/app/file.txt             # host → container

# ── Networks ─────────────────────────────────────────────────────

docker network ls                      # list networks
docker network create my-network       # create a bridge network
docker network inspect my-network      # show containers on network
docker network rm my-network           # delete network
docker network connect my-network my-container    # add container to network
docker network disconnect my-network my-container # remove from network

# ── Volumes ──────────────────────────────────────────────────────

docker volume ls                       # list volumes
docker volume create my-data           # create a volume
docker volume inspect my-data          # see volume details + mount point
docker volume rm my-data               # delete volume
docker volume prune                    # delete all unused volumes

# ── Registry ─────────────────────────────────────────────────────

docker login                           # login to Docker Hub
docker login registry.example.com     # login to private registry

docker tag my-app username/my-app:1.0.0    # tag for pushing
docker push username/my-app:1.0.0          # push to Docker Hub
docker pull username/my-app:1.0.0          # pull from Docker Hub

# ── System ───────────────────────────────────────────────────────

docker system df                       # disk usage by images/containers/volumes
docker system prune                    # remove all unused: containers, networks, images
docker system prune -a --volumes       # nuclear option: remove EVERYTHING unused
docker info                            # Docker system information
docker version                         # Docker version
```

---

## Useful One-Liners

```bash
# Stop all running containers
docker stop $(docker ps -q)

# Remove all stopped containers
docker rm $(docker ps -a -q)

# Remove all images
docker rmi $(docker images -q)

# See all container IPs
docker inspect -f '{{.Name}} - {{.NetworkSettings.IPAddress}}' $(docker ps -q)

# Find what's using a port
docker ps --filter "publish=80"

# Get a container's IP address
docker inspect -f '{{range.NetworkSettings.Networks}}{{.IPAddress}}{{end}}' container_name

# Tail logs with timestamp
docker logs -f --timestamps my-app

# Watch container resource usage
docker stats --format "table {{.Name}}\t{{.CPUPerc}}\t{{.MemUsage}}"
```

---

## This Project's Makefile Shortcuts

```bash
make dev        # docker compose up (dev mode)
make prod       # docker compose -f docker-compose.yml up -d (prod mode)
make down       # docker compose down
make logs       # docker compose logs -f
make ps         # docker compose ps
make rebuild    # docker compose up --build -d
make shell-app  # docker compose exec app sh
make shell-db   # docker compose exec db psql -U $DB_USER -d $DB_NAME
make clean      # docker compose down -v  ⚠️ deletes data!
```

→ **Next: [13 — Debugging](./13-debugging.md)**
