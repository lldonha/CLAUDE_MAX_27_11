-- ===========================================
-- CÓSMICA DREAD - Database Schema
-- PostgreSQL 16
-- ===========================================

-- Enable UUID extension
CREATE EXTENSION IF NOT EXISTS "uuid-ossp";

-- ===========================================
-- Jobs Table - Track pipeline executions
-- ===========================================
CREATE TABLE IF NOT EXISTS jobs (
    id SERIAL PRIMARY KEY,
    job_uuid UUID DEFAULT uuid_generate_v4() UNIQUE NOT NULL,
    job_type VARCHAR(100) NOT NULL DEFAULT 'two_sentence_horror',
    payload JSONB DEFAULT '{}',
    result JSONB DEFAULT '{}',
    status VARCHAR(50) DEFAULT 'pending' CHECK (status IN ('pending', 'running', 'completed', 'failed', 'cancelled')),
    error_message TEXT,
    created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    updated_at TIMESTAMP WITH TIME ZONE DEFAULT NOW()
);

-- Index for job lookups
CREATE INDEX IF NOT EXISTS idx_jobs_uuid ON jobs(job_uuid);
CREATE INDEX IF NOT EXISTS idx_jobs_status ON jobs(status);
CREATE INDEX IF NOT EXISTS idx_jobs_created ON jobs(created_at DESC);

-- ===========================================
-- Stories Table - Generated content
-- ===========================================
CREATE TABLE IF NOT EXISTS stories (
    id SERIAL PRIMARY KEY,
    job_id INTEGER REFERENCES jobs(id) ON DELETE CASCADE,
    theme VARCHAR(100),
    target_audience VARCHAR(100),
    title VARCHAR(500),
    synopsis TEXT,
    script JSONB DEFAULT '[]',
    audio_prompt TEXT,
    video_prompt TEXT,
    cta TEXT,
    status VARCHAR(50) DEFAULT 'draft' CHECK (status IN ('draft', 'generated', 'approved', 'rejected', 'published')),
    metadata JSONB DEFAULT '{}',
    created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    updated_at TIMESTAMP WITH TIME ZONE DEFAULT NOW()
);

-- Index for story lookups
CREATE INDEX IF NOT EXISTS idx_stories_job ON stories(job_id);
CREATE INDEX IF NOT EXISTS idx_stories_status ON stories(status);
CREATE INDEX IF NOT EXISTS idx_stories_language ON stories((metadata->>'language'));

-- ===========================================
-- Agent Interactions - LLM call logs
-- ===========================================
CREATE TABLE IF NOT EXISTS agent_interactions (
    id SERIAL PRIMARY KEY,
    job_id INTEGER REFERENCES jobs(id) ON DELETE CASCADE,
    agent_name VARCHAR(100) NOT NULL,
    input_payload JSONB DEFAULT '{}',
    output_payload JSONB DEFAULT '{}',
    status VARCHAR(50) DEFAULT 'success',
    model_used VARCHAR(100),
    tokens_used INTEGER,
    duration_ms INTEGER,
    metadata JSONB DEFAULT '{}',
    created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW()
);

-- Index for interaction lookups
CREATE INDEX IF NOT EXISTS idx_interactions_job ON agent_interactions(job_id);
CREATE INDEX IF NOT EXISTS idx_interactions_agent ON agent_interactions(agent_name);

-- ===========================================
-- Media Assets - Generated files
-- ===========================================
CREATE TABLE IF NOT EXISTS media_assets (
    id SERIAL PRIMARY KEY,
    story_id INTEGER REFERENCES stories(id) ON DELETE CASCADE,
    asset_type VARCHAR(50) NOT NULL CHECK (asset_type IN ('image', 'audio', 'video', 'thumbnail')),
    file_path TEXT,
    file_url TEXT,
    scene_index INTEGER,
    prompt_used TEXT,
    generation_params JSONB DEFAULT '{}',
    status VARCHAR(50) DEFAULT 'pending' CHECK (status IN ('pending', 'generating', 'completed', 'failed')),
    created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW()
);

-- Index for media lookups
CREATE INDEX IF NOT EXISTS idx_media_story ON media_assets(story_id);
CREATE INDEX IF NOT EXISTS idx_media_type ON media_assets(asset_type);

-- ===========================================
-- Production Queue - Video assembly
-- ===========================================
CREATE TABLE IF NOT EXISTS production_queue (
    id SERIAL PRIMARY KEY,
    story_id INTEGER REFERENCES stories(id) ON DELETE CASCADE,
    priority INTEGER DEFAULT 5,
    status VARCHAR(50) DEFAULT 'queued' CHECK (status IN ('queued', 'processing', 'completed', 'failed', 'cancelled')),
    scheduled_for TIMESTAMP WITH TIME ZONE,
    started_at TIMESTAMP WITH TIME ZONE,
    completed_at TIMESTAMP WITH TIME ZONE,
    output_path TEXT,
    metadata JSONB DEFAULT '{}',
    created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW()
);

-- Index for queue management
CREATE INDEX IF NOT EXISTS idx_queue_status ON production_queue(status);
CREATE INDEX IF NOT EXISTS idx_queue_priority ON production_queue(priority DESC, created_at ASC);

-- ===========================================
-- Trigger for updated_at
-- ===========================================
CREATE OR REPLACE FUNCTION update_updated_at_column()
RETURNS TRIGGER AS $$
BEGIN
    NEW.updated_at = NOW();
    RETURN NEW;
END;
$$ language 'plpgsql';

-- Apply trigger to tables
DROP TRIGGER IF EXISTS update_jobs_updated_at ON jobs;
CREATE TRIGGER update_jobs_updated_at
    BEFORE UPDATE ON jobs
    FOR EACH ROW
    EXECUTE FUNCTION update_updated_at_column();

DROP TRIGGER IF EXISTS update_stories_updated_at ON stories;
CREATE TRIGGER update_stories_updated_at
    BEFORE UPDATE ON stories
    FOR EACH ROW
    EXECUTE FUNCTION update_updated_at_column();

-- ===========================================
-- Useful Views
-- ===========================================

-- Pipeline status overview
CREATE OR REPLACE VIEW v_pipeline_status AS
SELECT 
    j.job_uuid,
    j.job_type,
    j.status as job_status,
    j.created_at as job_created,
    COUNT(DISTINCT s.id) as stories_count,
    COUNT(DISTINCT CASE WHEN s.metadata->>'language' = 'en-US' THEN s.id END) as has_english,
    COUNT(DISTINCT ma.id) as media_assets_count
FROM jobs j
LEFT JOIN stories s ON s.job_id = j.id
LEFT JOIN media_assets ma ON ma.story_id = s.id
GROUP BY j.id
ORDER BY j.created_at DESC;

-- Recent activity
CREATE OR REPLACE VIEW v_recent_activity AS
SELECT 
    'job' as activity_type,
    j.job_uuid::text as reference_id,
    j.status,
    j.created_at
FROM jobs j
WHERE j.created_at > NOW() - INTERVAL '24 hours'
UNION ALL
SELECT 
    'story' as activity_type,
    s.id::text as reference_id,
    s.status,
    s.created_at
FROM stories s
WHERE s.created_at > NOW() - INTERVAL '24 hours'
ORDER BY created_at DESC
LIMIT 50;

-- ===========================================
-- Sample data for testing (optional)
-- ===========================================

-- Uncomment to add test data:
-- INSERT INTO jobs (job_type, payload, status) VALUES 
--     ('two_sentence_horror', '{"story": "Test story"}', 'completed');
