-- Create a table to store geofences

CREATE TABLE geofences_base_v2 (
    fence_id INTEGER PRIMARY KEY,
    client_id TEXT NOT NULL,
    fence_name TEXT NOT NULL,
    geom GEOMETRY(MULTIPOLYGON, 4326) NOT NULL,
    anchor_point GEOMETRY(POINT, 4326) NOT null,
    path_line GEOMETRY(MULTILINESTRING,4326) not null
);

-- Create a type representing an offset geofence

CREATE TYPE geofence_displaced_type AS (
    fence_id INTEGER,
    fence_name TEXT,
    geofence GEOMETRY
);

-- Populate geofences in table

INSERT INTO geofences_base_v2 (fence_id, client_id, fence_name, geom, anchor_point, path_line)
VALUES 
(1,'001', 'Geocerca A', 
 ST_GeomFromText('MULTIPOLYGON(((2.16128734547457135 41.3512224156080137, 2.16139958632384666 41.35137955279699895, 2.16165212823471675 41.35120745016144639, 2.16153801670461965 41.35106153705738308, 2.16128734547457135 41.3512224156080137)))', 4326),
 ST_GeomFromText('POINT(2.16167270572375037 41.35138703552028261)', 4326),
 ST_GeomFromText('MultiLineString ((2.16166896436210898 41.35138610017986593, 2.16221146180027413 41.3511354289498172, 2.163404956164237 41.35103441218546294))', 4326)
),
(2,'001','Geocerca B', 
 ST_GeomFromText('MULTIPOLYGON(((2.16141268108959528 41.35139825960521165, 2.16150060308819469 41.3515273365818814, 2.16175501567988571 41.35136271666960539, 2.16165586959635903 41.35122802765047823, 2.16141268108959528 41.35139825960521165)))', 4326),
 ST_GeomFromText('POINT(2.16167270572375037 41.35138703552028261)', 4326),
 ST_GeomFromText('MultiLineString ((2.16166896436210898 41.35138610017986593, 2.16221146180027413 41.3511354289498172, 2.163404956164237 41.35103441218546294))', 4326)
);

--select * from geofences_base_v2;

-- Create function geofence_displacement_v2

CREATE OR REPLACE FUNCTION geofence_displacement_v2(
    p_fence1 geometry,
    p_fence2 geometry,
    p_anchor geometry,
    p_path geometry,
    x_target double precision,
    y_target double precision,
    p_fence1_id integer,
    p_fence1_name text,
    p_fence2_id integer,
    p_fence2_name text
)
RETURNS TABLE (
    fence_id integer,
    fence_name text,
    geofence geometry
)
LANGUAGE plpgsql
AS $$
DECLARE
    x_anchor double precision;
    y_anchor double precision;
    nearest_point geometry;
    dx double precision;
    dy double precision;
    target_point geometry;
BEGIN
    -- Coordenadas del punto de anclaje
    x_anchor := ST_X(p_anchor);
    y_anchor := ST_Y(p_anchor);

    -- Crear punto objetivo a partir de x_target, y_target
    target_point := ST_SetSRID(ST_MakePoint(x_target, y_target), ST_SRID(p_path));

    -- Buscar en el path el punto más cercano al destino
    nearest_point := ST_ClosestPoint(p_path, target_point);

    -- Calcular desplazamiento desde el punto de anclaje hacia el punto más cercano en la línea
    dx := ST_X(nearest_point) - x_anchor;
    dy := ST_Y(nearest_point) - y_anchor;

    -- Desplazar primera geocerca
    fence_id := p_fence1_id;
    fence_name := p_fence1_name;
    geofence := ST_Translate(p_fence1, dx, dy);
    RETURN NEXT;

    -- Desplazar segunda geocerca
    fence_id := p_fence2_id;
    fence_name := p_fence2_name;
    geofence := ST_Translate(p_fence2, dx, dy);
    RETURN NEXT;
END;
$$;


-- Example 1: displace geofences from an anchor point along the path

SELECT * FROM geofence_displacement_v2(
    ST_GeomFromText('MultiPolygon (((2.16128734547457135 41.3512224156080137, 2.16139958632384666 41.35137955279699895, 2.16165212823471675 41.35120745016144639, 2.16153801670461965 41.35106153705738308, 2.16128734547457135 41.3512224156080137)))', 4326),
    ST_GeomFromText('MultiPolygon (((2.16141268108959528 41.35139825960521165, 2.16150060308819469 41.3515273365818814, 2.16175501567988571 41.35136271666960539, 2.16165586959635903 41.35122802765047823, 2.16141268108959528 41.35139825960521165)))', 4326),
    ST_GeomFromText('Point (2.16167270572375037 41.35138703552028261)', 4326),
    ST_GeomFromText('MultiLineString ((2.16166896436210898 41.35138610017986593, 2.16221146180027413 41.3511354289498172, 2.163404956164237 41.35103441218546294))', 4326),
    2.16335632,41.35098952,   --new coordinate
    1,  -- p_fence1_id
    'Geocerca A',  -- p_fence1_name
    2, -- p_fence2_id
    'Geocerca B'   -- p_fence2_name
);

--coordenadas para probar
-- path:  MultiLineString ((2.16166896436210898 41.35138610017986593, 2.16221146180027413 41.3511354289498172, 2.163404956164237 41.35103441218546294))
-- pto1 :  2.16211045, 41.35118033
-- pto2 :  2.16335632,41.35098952

-- Example 1: displace geofences from an anchor point along the path

SELECT * FROM geofence_displacement_v2(
    ST_GeomFromText('MultiPolygon (((2.16128734547457135 41.3512224156080137, 2.16139958632384666 41.35137955279699895, 2.16165212823471675 41.35120745016144639, 2.16153801670461965 41.35106153705738308, 2.16128734547457135 41.3512224156080137)))', 4326),
    ST_GeomFromText('MultiPolygon (((2.16141268108959528 41.35139825960521165, 2.16150060308819469 41.3515273365818814, 2.16175501567988571 41.35136271666960539, 2.16165586959635903 41.35122802765047823, 2.16141268108959528 41.35139825960521165)))', 4326),
    ST_GeomFromText('Point (2.16167270572375037 41.35138703552028261)', 4326),
    ST_GeomFromText('MultiLineString ((2.16160536121418545 41.35140480698807153, 2.16054281450771057 41.35243368143976284, 2.16230499584133629 41.35228776833570663, 2.16402228083525205 41.35473087748826515, 2.1648079667801805 41.35785865582142407))', 4326),
    2.16435900,41.35782872,   --new coordinate
    1,  -- p_fence1_id
    'Geocerca A',  -- p_fence1_name
    2, -- p_fence2_id
    'Geocerca B'   -- p_fence2_name
);

-- path2: MultiLineString ((2.16160536121418545 41.35140480698807153, 2.16054281450771057 41.35243368143976284, 2.16230499584133629 41.35228776833570663, 2.16402228083525205 41.35473087748826515, 2.1648079667801805 41.35785865582142407))

-- point 1: 2.16120129, 41.35176772
-- point 2: 2.16174005,41.35235137
-- point 3: 2.16332639,41.35396764
-- point 4: 2.16435900,41.35782872



-- Example 2: displace geofences from an anchor point using geofences stored on geofences_base_v2

WITH
  f1 AS (SELECT * FROM geofences_base_v2 WHERE fence_id = 1),
  f2 AS (SELECT * FROM geofences_base_v2 WHERE fence_id = 2)
SELECT * FROM geofence_displacement_v2(
    (SELECT geom FROM f1),
    (SELECT geom FROM f2),
    (SELECT anchor_point FROM f1), 
    (SELECT path_line FROM f1),
    2.16435900,41.35782872,
    (SELECT fence_id FROM f1),
    (SELECT fence_name FROM f1),
    (SELECT fence_id FROM f2),
    (SELECT fence_name FROM f2)
);




-- Example 3:  check a point in displaced geofences

-- 2.16471630, 41.35770900 -- dentro de geocerca b
SELECT * FROM checkpoint_in_geofences(
    2.16471630, 41.35770900,
    ARRAY(
        SELECT ROW(fence_id, fence_name, geofence)::geofence_displaced_type
        FROM geofence_displacement_v2(
            ST_GeomFromText('MULTIPOLYGON (((2.16128734547457135 41.3512224156080137, 2.16139958632384666 41.35137955279699895, 2.16165212823471675 41.35120745016144639, 2.16153801670461965 41.35106153705738308, 2.16128734547457135 41.3512224156080137)))', 4326),
            ST_GeomFromText('MULTIPOLYGON (((2.16141268108959528 41.35139825960521165, 2.16150060308819469 41.3515273365818814, 2.16175501567988571 41.35136271666960539, 2.16165586959635903 41.35122802765047823, 2.16141268108959528 41.35139825960521165)))', 4326),
            ST_GeomFromText('POINT (2.16167270572375037 41.35138703552028261)', 4326),
            ST_GeomFromText('MultiLineString ((2.16160536121418545 41.35140480698807153, 2.16054281450771057 41.35243368143976284, 2.16230499584133629 41.35228776833570663, 2.16402228083525205 41.35473087748826515, 2.1648079667801805 41.35785865582142407))', 4326),
    		2.16435900,41.35782872,   --new coordinate
            1, 'Geocerca A',
            2, 'Geocerca B'
        )
    )
);


-- Example 4:  check a point in displaced geofences using geofences stored on geofences_base_v2

-- select * from geofences_base_v2

SELECT *
FROM checkpoint_in_geofences(
    2.16335632,41.35098952,
    ARRAY(
        SELECT ROW(d.fence_id, d.fence_name, d.geofence)::geofence_displaced_type
        FROM geofences_base_v2 f1
        JOIN geofences_base_v2 f2 ON f1.fence_id = 1 AND f2.fence_id = 2
        CROSS JOIN LATERAL (
            SELECT * FROM geofence_displacement_v2(
                f1.geom,
                f2.geom,
                f1.anchor_point,
                f1.path_line,
                2.16335632,41.35098952,
                f1.fence_id,
                f1.fence_name,
                f2.fence_id,
                f2.fence_name
            )
        ) AS d
    )
);
