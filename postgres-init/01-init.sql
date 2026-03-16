-- ════════════════════════════════════════════════════════
-- Database Initialization Script
-- Postgres runs ALL .sql files in this folder automatically
-- on first startup (when the data volume is empty).
-- ════════════════════════════════════════════════════════

-- Create the tasks table
CREATE TABLE IF NOT EXISTS tasks (
    -- Primary key: auto-incrementing integer
    id          SERIAL PRIMARY KEY,

    -- Task title: required, max 255 characters
    title       VARCHAR(255) NOT NULL,

    -- Optional description
    description TEXT,

    -- Whether the task is done (defaults to false)
    completed   BOOLEAN NOT NULL DEFAULT FALSE,

    -- Timestamps: auto-managed
    created_at  TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at  TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

-- Index for faster queries when sorting by creation time
CREATE INDEX IF NOT EXISTS idx_tasks_created_at ON tasks(created_at DESC);

-- Index for filtering by completed status
CREATE INDEX IF NOT EXISTS idx_tasks_completed ON tasks(completed);

-- ── Seed Data ─────────────────────────────────────────────────────
-- Insert some example tasks so the app isn't empty on first launch
INSERT INTO tasks (title, description) VALUES
    ('Read the Docker documentation',   'Check out docs.docker.com for deeper dives'),
    ('Build a production Docker setup', 'Multi-stage builds, health checks, volumes'),
    ('Learn Docker Compose',            'Define multi-service apps in one YAML file'),
    ('Set up CI/CD pipeline',           'Auto-build and push images on git push'),
    ('Study Nginx reverse proxy',       'Rate limiting, compression, security headers')
ON CONFLICT DO NOTHING;
