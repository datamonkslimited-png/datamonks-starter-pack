-- =============================================================================
-- DataMonks AI Business Assistant Platform — PostGIS Spatial Configuration
-- =============================================================================
-- File: 004_spatial_setup.sql
-- Description: PostGIS setup for African SME geospatial operations.
--   - SRID configuration (WGS 84 / EPSG:4326)
--   - Spatial indexes (GiST) on geography columns
--   - Core spatial utility functions
--   - Sample queries for common operations
-- =============================================================================
-- RUN ORDER: Execute AFTER 002_schema.sql
-- =============================================================================

-- =============================================================================
-- SECTION 1: POSTGIS VERIFICATION
-- =============================================================================

-- Verify PostGIS is properly installed
SELECT
    PostGIS_Version() AS postgis_version,
    ST_AsText(ST_GeomFromText('POINT(36.8219 -1.2921)', 4326)) AS sample_point;

-- =============================================================================
-- SECTION 2: SPATIAL INDEXES (GiST)
-- =============================================================================
-- GiST (Generalized Search Tree) indexes are optimal for range and
-- spatial searches. We use them on all geography columns.

-- Branches: index on location (GEOGRAPHY POINT)
-- Already created in schema: CREATE INDEX idx_branches_location ON branches USING GIST(location);
COMMENT ON INDEX idx_branches_location IS 'GiST spatial index for nearest-branch queries and distance calculations';

-- Delivery zones: index on area (GEOGRAPHY POLYGON)
-- Already created in schema: CREATE INDEX idx_delivery_zones_area ON delivery_zones USING GIST(area);
COMMENT ON INDEX idx_delivery_zones_area IS 'GiST spatial index for point-in-polygon delivery zone lookups';

-- Customers: index on location (GEOGRAPHY POINT)
-- Already created in schema: CREATE INDEX idx_customers_location ON customers USING GIST(location);
COMMENT ON INDEX idx_customers_location IS 'GiST spatial index for customer proximity searches and delivery routing';

-- Orders: index on delivery_location (GEOGRAPHY POINT)
-- Already created in schema: CREATE INDEX idx_orders_delivery_location ON orders USING GIST(delivery_location);
COMMENT ON INDEX idx_orders_delivery_location IS 'GiST spatial index for delivery route optimization';


-- =============================================================================
-- SECTION 3: SPATIAL FUNCTIONS
-- =============================================================================

-- ---------------------------------------------------------------------------
-- Function: find_nearest_branches
-- Description: Returns branches within a given radius from a customer location,
--              ordered by distance. Used for "find nearest store" feature.
-- ---------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION find_nearest_branches(
    p_customer_lat  DECIMAL(10,8),      -- Latitude in decimal degrees (WGS 84)
    p_customer_lon  DECIMAL(11,8),      -- Longitude in decimal degrees (WGS 84)
    p_radius_km     DECIMAL(8,2),       -- Search radius in kilometers
    p_limit         INTEGER DEFAULT 10, -- Max results
    p_tenant_id     UUID DEFAULT NULL   -- Optional: restrict to specific tenant
)
RETURNS TABLE (
    branch_id       UUID,
    tenant_id       UUID,
    branch_name     VARCHAR(255),
    branch_code     VARCHAR(20),
    address_line1   VARCHAR(255),
    city            VARCHAR(100),
    phone           VARCHAR(30),
    distance_km     DECIMAL(8,2),
    location        GEOGRAPHY(POINT, 4326)
)
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
    v_customer_point GEOGRAPHY(POINT, 4326);
BEGIN
    -- Create the customer location point
    v_customer_point := ST_SetSRID(
        ST_MakePoint(p_customer_lon, p_customer_lat),
        4326
    )::GEOGRAPHY(POINT, 4326);

    RETURN QUERY
    SELECT
        b.id                    AS branch_id,
        b.tenant_id             AS tenant_id,
        b.name                  AS branch_name,
        b.code                  AS branch_code,
        b.address_line1         AS address_line1,
        b.city                  AS city,
        b.phone                 AS phone,
        ROUND((ST_Distance(b.location, v_customer_point) / 1000.0)::DECIMAL, 2) AS distance_km,
        b.location
    FROM branches b
    WHERE b.is_active = TRUE
      AND b.accepts_orders = TRUE
      AND ST_DWithin(
          b.location::GEOGRAPHY,
          v_customer_point,
          p_radius_km * 1000  -- ST_DWithin uses meters
      )
      AND (p_tenant_id IS NULL OR b.tenant_id = p_tenant_id)
    ORDER BY ST_Distance(b.location::GEOGRAPHY, v_customer_point)
    LIMIT p_limit;
END;
$$;

COMMENT ON FUNCTION find_nearest_branches(DECIMAL, DECIMAL, DECIMAL, INTEGER, UUID) IS
'Finds the nearest active branches to a customer location within a given radius.
Parameters:
  p_customer_lat: Latitude in decimal degrees (-90 to 90)
  p_customer_lon: Longitude in decimal degrees (-180 to 180)
  p_radius_km: Search radius in kilometers
  p_limit: Maximum number of results (default 10)
  p_tenant_id: Optional tenant filter
Returns branches ordered by distance from customer.
Example:
  SELECT * FROM find_nearest_branches(-1.2921, 36.8219, 10, 5, ''tenant-uuid-here''::UUID);';


-- ---------------------------------------------------------------------------
-- Function: is_within_delivery_zone
-- Description: Checks if a customer location is within any delivery zone
--              of a specific branch. Used before accepting delivery orders.
-- ---------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION is_within_delivery_zone(
    p_customer_lat  DECIMAL(10,8),      -- Customer latitude
    p_customer_lon  DECIMAL(11,8),      -- Customer longitude
    p_branch_id     UUID                -- Branch to check delivery zones for
)
RETURNS TABLE (
    zone_id         UUID,
    zone_name       VARCHAR(100),
    is_inside       BOOLEAN,
    delivery_fee    DECIMAL(10,2),
    estimated_minutes INTEGER
)
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
    v_customer_point GEOGRAPHY(POINT, 4326);
BEGIN
    v_customer_point := ST_SetSRID(
        ST_MakePoint(p_customer_lon, p_customer_lat),
        4326
    )::GEOGRAPHY(POINT, 4326);

    RETURN QUERY
    SELECT
        dz.id               AS zone_id,
        dz.name             AS zone_name,
        ST_Contains(
            dz.area::GEOMETRY,
            v_customer_point::GEOMETRY
        ) AS is_inside,
        dz.delivery_fee     AS delivery_fee,
        dz.estimated_minutes AS estimated_minutes
    FROM delivery_zones dz
    WHERE dz.branch_id = p_branch_id
      AND dz.is_active = TRUE
      AND ST_Contains(
          dz.area::GEOMETRY,
          v_customer_point::GEOMETRY
      );
END;
$$;

COMMENT ON FUNCTION is_within_delivery_zone(DECIMAL, DECIMAL, UUID) IS
'Checks if a customer location falls within an active delivery zone for a branch.
Uses point-in-polygon test (ST_Contains). Returns all matching zones with fees.
Returns empty set if customer is outside all zones.
Example:
  SELECT * FROM is_within_delivery_zone(-1.2921, 36.8219, ''branch-uuid-here''::UUID);';


-- ---------------------------------------------------------------------------
-- Function: is_deliverable
-- Description: Simple boolean check — is this location deliverable by this branch?
-- ---------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION is_deliverable(
    p_customer_lat  DECIMAL(10,8),
    p_customer_lon  DECIMAL(11,8),
    p_branch_id     UUID
)
RETURNS BOOLEAN
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
    v_customer_point GEOGRAPHY(POINT, 4326);
    v_zone_count INTEGER;
BEGIN
    v_customer_point := ST_SetSRID(
        ST_MakePoint(p_customer_lon, p_customer_lat),
        4326
    )::GEOGRAPHY(POINT, 4326);

    SELECT COUNT(*) INTO v_zone_count
    FROM delivery_zones dz
    WHERE dz.branch_id = p_branch_id
      AND dz.is_active = TRUE
      AND ST_Contains(dz.area::GEOMETRY, v_customer_point::GEOMETRY);

    -- Also check max delivery distance if no zones defined
    IF v_zone_count = 0 THEN
        SELECT COUNT(*) INTO v_zone_count
        FROM branches b
        WHERE b.id = p_branch_id
          AND b.max_delivery_distance_km IS NOT NULL
          AND b.is_active = TRUE
          AND ST_DWithin(
              b.location::GEOGRAPHY,
              v_customer_point,
              b.max_delivery_distance_km * 1000
          );
    END IF;

    RETURN v_zone_count > 0;
END;
$$;

COMMENT ON FUNCTION is_deliverable(DECIMAL, DECIMAL, UUID) IS
'Returns TRUE if the customer location is deliverable by the given branch.
Checks both delivery zones and max_delivery_distance_km fallback.
Example:
  SELECT is_deliverable(-1.2921, 36.8219, ''branch-uuid''::UUID);';


-- ---------------------------------------------------------------------------
-- Function: calculate_delivery_distance
-- Description: Returns the straight-line (great circle) distance between
--              a branch and a customer location in kilometers.
-- ---------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION calculate_delivery_distance(
    p_branch_id     UUID,               -- Branch UUID
    p_customer_lat  DECIMAL(10,8),      -- Customer latitude
    p_customer_lon  DECIMAL(11,8)       -- Customer longitude
)
RETURNS DECIMAL(8,2)                    -- Distance in kilometers
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
    v_branch_location GEOGRAPHY(POINT, 4326);
    v_customer_point  GEOGRAPHY(POINT, 4326);
    v_distance_km     DECIMAL(8,2);
BEGIN
    -- Get the branch location
    SELECT b.location INTO v_branch_location
    FROM branches b
    WHERE b.id = p_branch_id;

    IF v_branch_location IS NULL THEN
        RETURN NULL;
    END IF;

    -- Create customer point
    v_customer_point := ST_SetSRID(
        ST_MakePoint(p_customer_lon, p_customer_lat),
        4326
    )::GEOGRAPHY(POINT, 4326);

    -- Calculate distance in meters, convert to km
    v_distance_km := ROUND(
        (ST_Distance(v_branch_location, v_customer_point) / 1000.0)::DECIMAL,
        2
    );

    RETURN v_distance_km;
END;
$$;

COMMENT ON FUNCTION calculate_delivery_distance(UUID, DECIMAL, DECIMAL) IS
'Calculates the great-circle distance between a branch and customer location.
Uses WGS 84 ellipsoid for accuracy. Returns distance in kilometers.
Note: This is straight-line distance, not road distance.
Example:
  SELECT calculate_delivery_distance(''branch-uuid'', -1.2921, 36.8219);';


-- ---------------------------------------------------------------------------
-- Function: calculate_delivery_distance_order
-- Description: Convenience function that calculates distance using order data.
-- ---------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION calculate_delivery_distance_order(
    p_order_id UUID
)
RETURNS DECIMAL(8,2)
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
    v_order RECORD;
    v_distance DECIMAL(8,2);
BEGIN
    SELECT o.branch_id, o.delivery_location
    INTO v_order
    FROM orders o
    WHERE o.id = p_order_id;

    IF v_order.branch_id IS NULL OR v_order.delivery_location IS NULL THEN
        RETURN NULL;
    END IF;

    SELECT calculate_delivery_distance(
        v_order.branch_id,
        ST_Y(v_order.delivery_location::GEOMETRY)::DECIMAL,
        ST_X(v_order.delivery_location::GEOMETRY)::DECIMAL
    ) INTO v_distance;

    RETURN v_distance;
END;
$$;

COMMENT ON FUNCTION calculate_delivery_distance_order(UUID) IS
'Calculates delivery distance for a specific order using stored coordinates.';


-- ---------------------------------------------------------------------------
-- Function: find_branches_in_polygon
-- Description: Find all branches within an arbitrary polygon area.
--              Useful for "show all branches in Nairobi" type queries.
-- ---------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION find_branches_in_polygon(
    p_wkt_polygon   TEXT,               -- Polygon in WKT format
    p_tenant_id     UUID DEFAULT NULL,
    p_limit         INTEGER DEFAULT 100
)
RETURNS TABLE (
    branch_id       UUID,
    tenant_id       UUID,
    branch_name     VARCHAR(255),
    city            VARCHAR(100),
    location        GEOGRAPHY(POINT, 4326)
)
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
    v_polygon GEOMETRY;
BEGIN
    v_polygon := ST_GeomFromText(p_wkt_polygon, 4326);

    RETURN QUERY
    SELECT
        b.id,
        b.tenant_id,
        b.name,
        b.city,
        b.location
    FROM branches b
    WHERE b.is_active = TRUE
      AND ST_Contains(v_polygon, b.location::GEOMETRY)
      AND (p_tenant_id IS NULL OR b.tenant_id = p_tenant_id)
    LIMIT p_limit;
END;
$$;

COMMENT ON FUNCTION find_branches_in_polygon(TEXT, UUID, INTEGER) IS
'Finds branches within a polygon defined by WKT. Useful for region-based queries.
WKT Example: ''POLYGON((36.7 -1.4, 37.0 -1.4, 37.0 -1.1, 36.7 -1.1, 36.7 -1.4))''
This defines a bounding box around central Nairobi.';


-- ---------------------------------------------------------------------------
-- Function: update_customer_location
-- Description: Update a customer's location from coordinates and reverse geocode.
--              In production, integrate with Google Maps / OpenStreetMap API.
-- ---------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION update_customer_location(
    p_customer_id   UUID,
    p_latitude      DECIMAL(10,8),
    p_longitude     DECIMAL(11,8),
    p_address       TEXT DEFAULT NULL     -- Optional: human-readable address
)
RETURNS VOID
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
    v_point GEOGRAPHY(POINT, 4326);
BEGIN
    v_point := ST_SetSRID(
        ST_MakePoint(p_longitude, p_latitude),
        4326
    )::GEOGRAPHY(POINT, 4326);

    UPDATE customers
    SET
        location = v_point,
        location_address = COALESCE(p_address, location_address),
        location_updated_at = NOW(),
        updated_at = NOW()
    WHERE id = p_customer_id;
END;
$$;

COMMENT ON FUNCTION update_customer_location(UUID, DECIMAL, DECIMAL, TEXT) IS
'Updates a customer location from lat/lon coordinates. Call this when customer shares location via WhatsApp/IG.';


-- =============================================================================
-- SECTION 4: DELIVERY ZONE UTILITY FUNCTIONS
-- =============================================================================

-- Create a circular delivery zone around a branch
CREATE OR REPLACE FUNCTION create_circular_delivery_zone(
    p_tenant_id     UUID,
    p_branch_id     UUID,
    p_name          VARCHAR(100),
    p_radius_km     DECIMAL(8,2),
    p_delivery_fee  DECIMAL(10,2) DEFAULT 0,
    p_estimated_minutes INTEGER DEFAULT NULL
)
RETURNS UUID
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
    v_branch_location GEOGRAPHY(POINT, 4326);
    v_zone_id UUID;
    v_circle GEOGRAPHY(POLYGON, 4326);
BEGIN
    -- Get branch location
    SELECT b.location INTO v_branch_location
    FROM branches b
    WHERE b.id = p_branch_id AND b.tenant_id = p_tenant_id;

    IF v_branch_location IS NULL THEN
        RAISE EXCEPTION 'Branch % not found for tenant %', p_branch_id, p_tenant_id;
    END IF;

    -- Create a circular polygon around the branch
    v_circle := ST_Buffer(
        v_branch_location::GEOGRAPHY,
        p_radius_km * 1000  -- Convert km to meters
    )::GEOGRAPHY(POLYGON, 4326);

    -- Insert the delivery zone
    INSERT INTO delivery_zones (
        tenant_id, branch_id, name, area,
        delivery_fee, estimated_minutes, is_active
    ) VALUES (
        p_tenant_id, p_branch_id, p_name, v_circle,
        p_delivery_fee, p_estimated_minutes, TRUE
    )
    RETURNING id INTO v_zone_id;

    RETURN v_zone_id;
END;
$$;

COMMENT ON FUNCTION create_circular_delivery_zone(UUID, UUID, VARCHAR, DECIMAL, DECIMAL, INTEGER) IS
'Creates a circular delivery zone around a branch. Returns the new zone UUID.';


-- =============================================================================
-- SECTION 5: SAMPLE SPATIAL QUERIES
-- =============================================================================

-- These are example queries that applications will commonly execute.
-- Uncomment and adapt as needed.

/*
-- EXAMPLE 1: Find 5 nearest branches to a customer in Westlands, Nairobi
SELECT * FROM find_nearest_branches(
    -1.2682,    -- latitude (Westlands)
    36.8111,    -- longitude (Westlands)
    15,         -- radius: 15km
    5,          -- limit: 5 results
    NULL        -- all tenants (or specify tenant UUID)
);

-- EXAMPLE 2: Check if a customer location is deliverable
SELECT is_deliverable(-1.2921, 36.8219, 'branch-uuid-here'::UUID);

-- EXAMPLE 3: Get all delivery zones for a branch with customer counts
SELECT
    dz.id AS zone_id,
    dz.name AS zone_name,
    dz.delivery_fee,
    COUNT(DISTINCT c.id) AS customers_in_zone
FROM delivery_zones dz
LEFT JOIN customers c ON ST_Contains(
    dz.area::GEOMETRY,
    c.location::GEOMETRY
)
WHERE dz.branch_id = 'branch-uuid-here'::UUID
  AND dz.is_active = TRUE
GROUP BY dz.id, dz.name, dz.delivery_fee
ORDER BY dz.name;

-- EXAMPLE 4: List today's delivery orders with distances
SELECT
    o.order_number,
    c.display_name AS customer_name,
    o.delivery_address,
    calculate_delivery_distance_order(o.id) AS distance_km,
    o.status,
    o.delivery_estimated_at
FROM orders o
JOIN customers c ON c.id = o.customer_id
WHERE o.delivery_type = 'delivery'
  AND o.status IN ('processing', 'ready', 'out_for_delivery')
  AND DATE(o.created_at) = CURRENT_DATE
ORDER BY distance_km;

-- EXAMPLE 5: Find all branches within a bounding box (e.g., "Nairobi area")
SELECT * FROM find_branches_in_polygon(
    'POLYGON((36.7 -1.4, 37.0 -1.4, 37.0 -1.1, 36.7 -1.1, 36.7 -1.4))'
);

-- EXAMPLE 6: Count orders by delivery zone for analytics
SELECT
    dz.name AS zone_name,
    COUNT(o.id) AS order_count,
    SUM(o.total) AS total_revenue
FROM delivery_zones dz
LEFT JOIN orders o ON ST_Contains(
    dz.area::GEOMETRY,
    o.delivery_location::GEOMETRY
)
WHERE dz.tenant_id = 'tenant-uuid'::UUID
  AND o.created_at > NOW() - INTERVAL '30 days'
GROUP BY dz.id, dz.name
ORDER BY order_count DESC;

-- EXAMPLE 7: Update delivery distance on order insert/update
-- This would be a trigger, but shown here as manual example:
UPDATE orders
SET delivery_distance_km = calculate_delivery_distance(
    branch_id,
    ST_Y(delivery_location::GEOMETRY)::DECIMAL,
    ST_X(delivery_location::GEOMETRY)::DECIMAL
)
WHERE delivery_type = 'delivery'
  AND delivery_location IS NOT NULL
  AND delivery_distance_km IS NULL;

-- EXAMPLE 8: Generate a delivery route from a branch
-- (Simple ordering by distance, not a full TSP solution)
WITH customer_distances AS (
    SELECT
        o.id AS order_id,
        o.order_number,
        c.display_name,
        calculate_delivery_distance(o.branch_id,
            ST_Y(c.location::GEOMETRY)::DECIMAL,
            ST_X(c.location::GEOMETRY)::DECIMAL
        ) AS distance_km,
        o.status
    FROM orders o
    JOIN customers c ON c.id = o.customer_id
    WHERE o.branch_id = 'branch-uuid'::UUID
      AND o.status = 'ready'
      AND o.delivery_type = 'delivery'
)
SELECT * FROM customer_distances
ORDER BY distance_km
LIMIT 20;

-- EXAMPLE 9: Find customers near a new branch opening (marketing use case)
SELECT
    c.id,
    c.display_name,
    c.phone,
    ST_Distance(
        c.location,
        (SELECT b.location FROM branches b WHERE b.id = 'new-branch-uuid'::UUID)
    ) / 1000.0 AS distance_km
FROM customers c
WHERE c.tenant_id = 'tenant-uuid'::UUID
  AND ST_DWithin(
      c.location,
      (SELECT b.location FROM branches b WHERE b.id = 'new-branch-uuid'::UUID),
      5000  -- Within 5km
  )
ORDER BY distance_km
LIMIT 100;
*/


-- =============================================================================
-- SECTION 6: SPATIAL TRIGGER — Auto-update delivery distance on orders
-- =============================================================================

-- Automatically calculates and stores delivery distance when an order's
-- delivery location or branch changes.
CREATE OR REPLACE FUNCTION auto_update_delivery_distance()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
    v_distance DECIMAL(8,2);
BEGIN
    -- Only process delivery orders with valid location and branch
    IF NEW.delivery_type = 'delivery'
       AND NEW.delivery_location IS NOT NULL
       AND NEW.branch_id IS NOT NULL
    THEN
        v_distance := calculate_delivery_distance(
            NEW.branch_id,
            ST_Y(NEW.delivery_location::GEOMETRY)::DECIMAL,
            ST_X(NEW.delivery_location::GEOMETRY)::DECIMAL
        );
        NEW.delivery_distance_km = v_distance;
    END IF;

    RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS trg_orders_delivery_distance ON orders;
CREATE TRIGGER trg_orders_delivery_distance
    BEFORE INSERT OR UPDATE OF delivery_location, branch_id ON orders
    FOR EACH ROW
    EXECUTE FUNCTION auto_update_delivery_distance();

COMMENT ON FUNCTION auto_update_delivery_distance() IS 'Trigger function that auto-calculates delivery_distance_km when delivery_location or branch_id changes.';


-- =============================================================================
-- SECTION 7: SPATIAL DATA VALIDATION
-- =============================================================================

-- Ensure all branch locations have valid SRID
CREATE OR REPLACE FUNCTION validate_branch_location()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
BEGIN
    IF NEW.location IS NOT NULL THEN
        IF ST_SRID(NEW.location::GEOMETRY) != 4326 THEN
            RAISE EXCEPTION 'Branch location must use SRID 4326 (WGS 84). Got: %',
                ST_SRID(NEW.location::GEOMETRY);
        END IF;

        -- Validate coordinates are within reasonable bounds for Earth
        IF ABS(ST_Y(NEW.location::GEOMETRY)) > 90 OR ABS(ST_X(NEW.location::GEOMETRY)) > 180 THEN
            RAISE EXCEPTION 'Invalid coordinates: lat=%, lon=%. Latitude must be [-90,90], Longitude [-180,180]',
                ST_Y(NEW.location::GEOMETRY), ST_X(NEW.location::GEOMETRY);
        END IF;
    END IF;

    RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS trg_branches_validate_location ON branches;
CREATE TRIGGER trg_branches_validate_location
    BEFORE INSERT OR UPDATE OF location ON branches
    FOR EACH ROW
    EXECUTE FUNCTION validate_branch_location();

COMMENT ON FUNCTION validate_branch_location() IS 'Validates that branch coordinates are valid WGS 84 (SRID 4326) within Earth bounds.';
