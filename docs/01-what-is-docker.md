# 01 — What is Docker?

## The Problem Docker Solves

Imagine you build a web app on your laptop. It works perfectly.
You send the code to a teammate. They run it. It crashes.

They have a different version of Node.js. Or a different OS. Or a library that
behaves slightly differently on Windows vs Mac vs Linux.

This is the classic **"works on my machine"** problem.

Before Docker, the solutions were:
- Long setup guides ("install Node 18, then Postgres 15, then run these 12 commands...")
- Virtual Machines (heavy, slow, huge disk usage)
- Hoping everyone's environment is identical (never works)

**Docker's solution:** Package your app AND its entire environment into a single
portable unit called a **container**. Now it runs identically everywhere.

---

## The Shipping Container Analogy

Before standardized shipping containers (1950s), loading a ship was chaos.
Bananas needed special handling. Electronics needed different storage.
Every ship, port, and truck had to be custom-configured for each cargo type.

After containers: everything goes into the same standard steel box.
Doesn't matter if it's bananas or semiconductors. Same box, same crane, same truck.

**Docker works the same way for software.**

Your app, its runtime, its dependencies, its config — all in one standard container.
Doesn't matter if it runs on your laptop, a colleague's Windows PC, or a Linux
server in Tokyo. Same container. Same behavior.

---

## Containers vs Virtual Machines

People often confuse Docker containers with Virtual Machines (VMs). They solve
similar problems but in completely different ways.

### Virtual Machine

```
┌─────────────────────────────────────────────┐
│                 Your Laptop                 │
│  ┌───────────────────────────────────────┐  │
│  │         Hypervisor (VMware etc)       │  │
│  │  ┌─────────────┐  ┌─────────────┐    │  │
│  │  │    VM 1     │  │    VM 2     │    │  │
│  │  │  Guest OS   │  │  Guest OS   │    │  │
│  │  │  (Ubuntu)   │  │  (CentOS)   │    │  │
│  │  │    App A    │  │    App B    │    │  │
│  │  └─────────────┘  └─────────────┘    │  │
│  └───────────────────────────────────────┘  │
│              Host OS (Windows)              │
└─────────────────────────────────────────────┘
```

A VM boots a **full operating system** inside your OS. Each VM is typically
1–30 GB and takes 30–60 seconds to start. Heavy, but very isolated.

### Docker Container

```
┌─────────────────────────────────────────────┐
│                 Your Laptop                 │
│  ┌───────────────────────────────────────┐  │
│  │           Docker Engine               │  │
│  │  ┌──────────┐  ┌──────────┐          │  │
│  │  │Container │  │Container │          │  │
│  │  │  App A   │  │  App B   │          │  │
│  │  │ + libs   │  │ + libs   │          │  │
│  │  └──────────┘  └──────────┘          │  │
│  └───────────────────────────────────────┘  │
│              Host OS (any)                  │
└─────────────────────────────────────────────┘
```

A container shares the host OS kernel. It only packages the app and its
libraries. Containers are typically 5–500 MB and start in milliseconds.

### Side-by-Side Comparison

| Feature | Virtual Machine | Docker Container |
|---------|----------------|-----------------|
| Size | 1–30 GB | 5–500 MB |
| Startup time | 30–60 seconds | Milliseconds |
| OS overhead | Full guest OS | Shares host kernel |
| Isolation | Very strong | Strong (process-level) |
| Performance | Some overhead | Near-native |
| Use case | Full OS isolation | App isolation |

**When to use VMs:** You need to run a completely different OS (e.g., running
Linux on a Windows host for development), or you need very strict hardware-level
isolation (multi-tenant cloud servers).

**When to use Docker:** You want to package and run applications consistently.
This is 95% of use cases.

---

## Core Docker Concepts (Overview)

Before diving into each one deeply, here's the map:

```
Docker Hub (Registry)
       │
       │  docker pull
       ▼
   Docker Image  ──── docker build ────  Dockerfile
       │
       │  docker run
       ▼
 Docker Container
```

**Dockerfile** — A recipe. A text file with instructions to build an image.
```
"Start with Ubuntu. Install Node.js. Copy my code. Run it."
```

**Docker Image** — The built result. A read-only snapshot of an environment.
Like a template. You don't run an image — you create containers from it.

**Docker Container** — A running instance of an image. This is the live process.
You can create 100 containers from the same image.

**Docker Registry** — Where images are stored and shared. Docker Hub is the
default public registry. You can also run private registries.

**Docker Compose** — A tool to define and run multi-container apps using a
single YAML file. Instead of running 5 `docker run` commands with 20 flags each,
you write it all in `docker-compose.yml` and run `docker compose up`.

---

## How Docker Works Under the Hood

Docker uses three Linux kernel features:

**Namespaces** — Isolate what a container can see.
Each container gets its own view of: processes, network, filesystem, users.
A container's process can't see processes in other containers.

**cgroups (Control Groups)** — Limit what a container can use.
CPU limits, memory limits, I/O limits. Prevent one container from starving others.

**Union Filesystems** — Stack filesystem layers.
Each Dockerfile instruction adds a layer. Layers are shared across images.
If 10 images all start `FROM ubuntu:22.04`, they all share the same Ubuntu layer.
Not stored 10 times — stored once, reused 10 times.

You don't need to know this deeply to use Docker. But it explains why containers
are so lightweight: they reuse the host kernel and share common layers.

---

## Where Docker Runs

Docker runs on:
- Linux (natively — containers ARE Linux processes)
- macOS (via Docker Desktop, which runs a small Linux VM in the background)
- Windows (via Docker Desktop + WSL2)
- Every major cloud: AWS, GCP, Azure, DigitalOcean, etc.

This is why "build once, run anywhere" actually works.

---

## In This Project

This project uses Docker to run:
1. **PostgreSQL** — without installing Postgres on your machine
2. **Node.js API** — packaged with exact dependencies, runs identically in dev and prod
3. **Nginx** — configured exactly as it would be on a production server

You don't need Postgres, Node.js, or Nginx installed locally.
Docker handles everything.

→ **Next: [02 — Images and Layers](./02-images-and-layers.md)**
