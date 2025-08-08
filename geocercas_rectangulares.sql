-- Create a table to store geofences

CREATE TABLE geofences_base (
    fence_id INTEGER PRIMARY KEY,
    client_id TEXT NOT NULL,
    fence_name TEXT NOT NULL,
    geom GEOMETRY(MULTIPOLYGON, 4326) NOT NULL,
    anchor_point GEOMETRY(POINT, 4326) NOT NULL
);

-- Create a type representing an offset geofence

CREATE TYPE geofence_displaced_type AS (
    fence_id INTEGER,
    fence_name TEXT,
    geofence GEOMETRY
);

-- Populate geofences in table

INSERT INTO geofences_base (fence_id, client_id, fence_name, geom, anchor_point)
VALUES 
(1,'001', 'Geocerca A', 
 ST_GeomFromText('MULTIPOLYGON(((2.16128734547457135 41.3512224156080137, 2.16139958632384666 41.35137955279699895, 2.16165212823471675 41.35120745016144639, 2.16153801670461965 41.35106153705738308, 2.16128734547457135 41.3512224156080137)))', 4326),
 ST_GeomFromText('POINT(2.16167270572375037 41.35138703552028261)', 4326)
),
(2,'001','Geocerca B', 
 ST_GeomFromText('MULTIPOLYGON(((2.16141268108959528 41.35139825960521165, 2.16150060308819469 41.3515273365818814, 2.16175501567988571 41.35136271666960539, 2.16165586959635903 41.35122802765047823, 2.16141268108959528 41.35139825960521165)))', 4326),
 ST_GeomFromText('POINT(2.16167270572375037 41.35138703552028261)', 4326)
);

-- Create function geofence_displacement

CREATE OR REPLACE FUNCTION geofence_displacement(
    p_fence1 geometry,
    p_fence2 geometry,
    p_anchor geometry,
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
    dx double precision;
    dy double precision;
BEGIN
    -- Obtain coordinates of the anchor point
    x_anchor := ST_X(p_anchor);
    y_anchor := ST_Y(p_anchor);

    -- Calculate displacement in X and Y
    dx := x_target - x_anchor;
    dy := y_target - y_anchor;

    -- Return the first displaced geofence
    fence_id := p_fence1_id;
    fence_name := p_fence1_name;
    geofence := ST_Translate(p_fence1, dx, dy);
    RETURN NEXT;

    -- Return the second displaced geofence
    fence_id := p_fence2_id;
    fence_name := p_fence2_name;
    geofence := ST_Translate(p_fence2, dx, dy);
    RETURN NEXT;
END;
$$;


-- Create function checkpoint_in_geofences

CREATE OR REPLACE FUNCTION checkpoint_in_geofences(
    p_x DOUBLE PRECISION,
    p_y DOUBLE PRECISION,
    geofences geofence_displaced_type[]
)
RETURNS TABLE (
    fence_id INTEGER,
    fence_name TEXT,
    status TEXT
)
LANGUAGE plpgsql
AS $$
DECLARE
    point GEOMETRY;
    r geofence_displaced_type;
BEGIN
    -- Create the point
    point := ST_SetSRID(ST_MakePoint(p_x, p_y), 4326);

    -- Iterate through each geofence in the array
    FOREACH r IN ARRAY geofences
    LOOP
        fence_id := r.fence_id;
        fence_name := r.fence_name;
        status := CASE
                    WHEN ST_Contains(r.geofence, point) THEN 'DENTRO'
                    ELSE 'FUERA'
                  END;
        RETURN NEXT;
    END LOOP;
END;
$$;


------ EXAMPLES ------------

-- Example 1: displace geofences from an anchor point

SELECT * FROM geofence_displacement(
    ST_GeomFromText('MultiPolygon (((2.16128734547457135 41.3512224156080137, 2.16139958632384666 41.35137955279699895, 2.16165212823471675 41.35120745016144639, 2.16153801670461965 41.35106153705738308, 2.16128734547457135 41.3512224156080137)))', 4326),
    ST_GeomFromText('MultiPolygon (((2.16141268108959528 41.35139825960521165, 2.16150060308819469 41.3515273365818814, 2.16175501567988571 41.35136271666960539, 2.16165586959635903 41.35122802765047823, 2.16141268108959528 41.35139825960521165)))', 4326),
    ST_GeomFromText('Point (2.16167270572375037 41.35138703552028261)', 4326),
    2.16580036295585776,41.35723946046958588,  --new coordinate
    1,  -- p_fence1_id
    'Geocerca A',  -- p_fence1_name
    2, -- p_fence2_id
    'Geocerca B'   -- p_fence2_name
);


-- Example 2: displace geofences from an anchor point using geofences stored on geofences_base 

WITH
  f1 AS (SELECT * FROM geofences_base WHERE fence_id = 1),
  f2 AS (SELECT * FROM geofences_base WHERE fence_id = 2)
SELECT * FROM geofence_displacement(
    (SELECT geom FROM f1),
    (SELECT geom FROM f2),
    (SELECT anchor_point FROM f1), 
    2.16580036295585776,41.35723946046958588,
    (SELECT fence_id FROM f1),
    (SELECT fence_name FROM f1),
    (SELECT fence_id FROM f2),
    (SELECT fence_name FROM f2)
);



-- Example 3:  check a point in displaced geofences

SELECT * FROM checkpoint_in_geofences(
    2.1615, 41.3513,
    ARRAY(
        SELECT ROW(fence_id, fence_name, geofence)::geofence_displaced_type
        FROM geofence_displacement(
            ST_GeomFromText('MULTIPOLYGON (((2.16128734547457135 41.3512224156080137, 2.16139958632384666 41.35137955279699895, 2.16165212823471675 41.35120745016144639, 2.16153801670461965 41.35106153705738308, 2.16128734547457135 41.3512224156080137)))', 4326),
            ST_GeomFromText('MULTIPOLYGON (((2.16141268108959528 41.35139825960521165, 2.16150060308819469 41.3515273365818814, 2.16175501567988571 41.35136271666960539, 2.16165586959635903 41.35122802765047823, 2.16141268108959528 41.35139825960521165)))', 4326),
            ST_GeomFromText('POINT (2.16167270572375037 41.35138703552028261)', 4326),
            2.16167270572375037, 41.35138703552028261,
            1, 'Geocerca A',
            2, 'Geocerca B'
        )
    )
);

-- Example 4:  check a point in displaced geofences using geofences stored on geofences_base

SELECT *
FROM checkpoint_in_geofences(
    2.1615, 41.3513,
    ARRAY(
        SELECT ROW(d.fence_id, d.fence_name, d.geofence)::geofence_displaced_type
        FROM geofences_base f1
        JOIN geofences_base f2 ON f1.fence_id = 1 AND f2.fence_id = 2
        CROSS JOIN LATERAL (
            SELECT * FROM geofence_displacement(
                f1.geom,
                f2.geom,
                f1.anchor_point,
                2.16167270572375037, 41.35138703552028261,
                f1.fence_id,
                f1.fence_name,
                f2.fence_id,
                f2.fence_name
            )
        ) AS d
    )
);

-- Example points --

-- pto origen: 2.16167270572375037, 41.35138703552028261
-- pto 2: 2.16186445050792919,41.35165734889896072
-- pto 3: 2.16283720453498418,41.35305661815325351
-- pto 4: 2.16580036295585776,41.35723946046958588


-- Example 5:

INSERT INTO geofences_base (fence_id, client_id, fence_name, geom, anchor_point)
VALUES 
(3,'002', 'Geocerca Irregular 1', 
 ST_GeomFromText('MultiPolygon (((2.16177559316892065 41.35190895546941192, 2.1618317135935583 41.3520062308721208, 2.16188035129491096 41.35199126542554637, 2.16192524763462135 41.35189024866119922, 2.16197762669761628 41.35179297325849745, 2.16204871256882436 41.35181542142834843, 2.16221333248109504 41.35184161095985189, 2.16223578065095001 41.3517667837270011, 2.16211979844003199 41.35168447377086665, 2.16195143716611859 41.35168447377086665, 2.16182048950863059 41.35177426645028476, 2.16177559316892065 41.35190895546941192)))', 4326),
 ST_GeomFromText('Point (2.16203374712225438 41.35200248951047541)', 4326)
),
(4,'002','Geocerca Irregular 2', 
 ST_GeomFromText('MultiPolygon (((2.16186538584834098 41.35203242040361715, 2.16192524763462135 41.352152143976177, 2.16197014397433129 41.35210724763646795, 2.16211605707838972 41.35200248951047541, 2.16229564243723038 41.35195759317076636, 2.16239665920157842 41.35183038687492285, 2.16225822882080498 41.35176304236535572, 2.16223952201259273 41.35185657640641921, 2.16205993665375162 41.35184909368313555, 2.161981368059259 41.35183038687492285, 2.16191776491133592 41.35202119631868811, 2.16186538584834098 41.35203242040361715)))', 4326),
 ST_GeomFromText('Point (2.16203374712225438 41.35200248951047541)', 4326)
);

select *from geofences_base;


-- desplazando la geocerca a 2.16326839646428493,41.35374970539754003
WITH
  f1 AS (SELECT * FROM geofences_base WHERE fence_id = 3),
  f2 AS (SELECT * FROM geofences_base WHERE fence_id = 4)
SELECT * FROM geofence_displacement(
    (SELECT geom FROM f1),
    (SELECT geom FROM f2),
    (SELECT anchor_point FROM f1), 
    2.16326839646428493,41.35374970539754003,
    (SELECT fence_id FROM f1),
    (SELECT fence_name FROM f1),
    (SELECT fence_id FROM f2),
    (SELECT fence_name FROM f2)
);

-- Puntos para verificar --

-- Fuera de las geocercas: 2.16334697,41.35389188  
-- en geocerca 4: 2.16327214,41.35373474  
-- en geocerca 3: 2.16326466,41.35351026   
-- en geocerca 3: 2.16306777,41.35375064   


SELECT *
FROM checkpoint_in_geofences(
    2.16306777,41.35375064,
    ARRAY(
        SELECT ROW(d.fence_id, d.fence_name, d.geofence)::geofence_displaced_type
        FROM geofences_base f1
        JOIN geofences_base f2 ON f1.fence_id = 3 AND f2.fence_id = 4
        CROSS JOIN LATERAL (
            SELECT * FROM geofence_displacement(
                f1.geom,
                f2.geom,
                f1.anchor_point,
                2.16326839646428493,41.35374970539754003,
                f1.fence_id,
                f1.fence_name,
                f2.fence_id,
                f2.fence_name
            )
        ) AS d
    )
);