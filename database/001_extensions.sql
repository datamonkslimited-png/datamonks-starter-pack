-- =============================================================================
-- DataMonks AI Business Assistant Platform — Extension Setup
-- =============================================================================
-- File: 001_extensions.sql
-- Description: Enable required PostgreSQL extensions for the platform.
--   - uuid-ossp : UUID generation for primary keys
--   - postgis   : Spatial data types and operations (branches, delivery zones)
--   - pgvector  : Vector embeddings for AI/RAG semantic search on products
--
-- Run this first before any other schema files.
-- =============================================================================

-- Enable the UUID-OSSP extension for generating v4 UUIDs.
-- Used as primary keys across all tables for distributed-safe identifiers.
CREATE EXTENSION IF NOT EXISTS "uuid-ossp";

-- Enable PostGIS for geospatial data support.
-- Required for:
--   - branch locations (geometry POINT)
--   - delivery zones (geometry POLYGON)
--   - customer coordinates for order routing
--   - spatial queries (nearest branch, distance calculations)
CREATE EXTENSION IF NOT EXISTS "postgis";

-- Enable pgvector for vector embedding storage and similarity search.
-- Required for:
--   - product vector embeddings (768-1536 dimensions)
--   - RAG semantic search over product catalog
--   - AI memory embeddings
CREATE EXTENSION IF NOT EXISTS "vector";

-- Verify extensions are installed
SELECT
    e.name AS extension_name,
    e.extversion AS version,
    e.extnamespace::regnamespace AS schema
FROM pg_extension e
WHERE e.name IN ('uuid-ossp', 'postgis', 'vector')
ORDER BY e.name;
