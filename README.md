# Piloto de Geocercas Rectangulares

- Este piloto implementa un sistema completo para el manejo de geocercas (geofences) en PostgreSQL con PostGIS, permitiendo el desplazamiento de geocercas desde un punto de anclaje y la verificación de puntos dentro de las geocercas desplazadas (**geocercas_rectangulares.sql**).

- Una versión mejorada desplaza geocercas siguiendo una trayectoria predefinida (**geocercas_rectangulares_trayectoria.sql**).

## Descripción General

El sistema permite:
- Almacenar geocercas con sus puntos de anclaje
- Desplazar geocercas desde un punto de anclaje a nuevas coordenadas
- Desplazar geocercas siguiendo una trayectoria predefinida
- Verificar si un punto específico se encuentra dentro de las geocercas desplazadas
- Manejar múltiples geocercas simultáneamente

## Requisitos

- **PostgreSQL** 9.6 o superior
- **PostGIS** 2.5 o superior
- **Extensión PostGIS** habilitada en la base de datos
- Permisos de ejecución para funciones **PL/pgSQL**

### Habilitar PostGIS

```sql
CREATE EXTENSION IF NOT EXISTS postgis;
```


## Estructura de la Base de Datos

### Tabla `geofences_base`

Almacena las geocercas base con sus metadatos:

```sql
CREATE TABLE geofences_base (
    fence_id INTEGER PRIMARY KEY,        -- Identificador único de la geocerca
    client_id TEXT NOT NULL,             -- ID del cliente
    fence_name TEXT NOT NULL,            -- Nombre descriptivo de la geocerca
    geom GEOMETRY(MULTIPOLYGON, 4326) NOT NULL,  -- Geometría de la geocerca (WGS84)
    anchor_point GEOMETRY(POINT, 4326) NOT NULL  -- Punto de anclaje (WGS84)
);
```

**Campos:**
- `fence_id`: Identificador único de la geocerca
- `client_id`: Identificador del cliente
- `fence_name`: Nombre descriptivo de la geocerca
- `geom`: Geometría de la geocerca (formato MULTIPOLYGON, SRID 4326)
- `anchor_point`: Punto de anclaje para el desplazamiento (formato POINT, SRID 4326)

### Tabla Extendida: `geofences_base_v2`

```sql
CREATE TABLE geofences_base_v2 (
    fence_id INTEGER PRIMARY KEY,
    client_id TEXT NOT NULL,
    fence_name TEXT NOT NULL,
    geom GEOMETRY(MULTIPOLYGON, 4326) NOT NULL,
    anchor_point GEOMETRY(POINT, 4326) NOT NULL,
    path_line GEOMETRY(MULTILINESTRING, 4326) NOT NULL
);
```

**Campos adicionales:**
- `path_line`: Línea de trayectoria para desplazamiento guiado (formato MULTILINESTRING, SRID 4326)


## Tipos de Datos Personalizados

### `geofence_displaced_type`

Tipo compuesto para representar geocercas desplazadas:

```sql
CREATE TYPE geofence_displaced_type AS (
    fence_id INTEGER,
    fence_name TEXT,
    geofence GEOMETRY
);
```

Este tipo representa una geocerca desplazada con su identificador, nombre y geometría.

## Funciones Principales

### 1. `geofence_displacement()`

Desplaza dos geocercas desde un punto de anclaje a nuevas coordenadas objetivo.

**Parámetros:**
- `p_fence1`: Geometría de la primera geocerca
- `p_fence2`: Geometría de la segunda geocerca  
- `p_anchor`: Punto de anclaje original
- `x_target`: Coordenada X objetivo
- `y_target`: Coordenada Y objetivo
- `p_fence1_id`: ID de la primera geocerca
- `p_fence1_name`: Nombre de la primera geocerca
- `p_fence2_id`: ID de la segunda geocerca
- `p_fence2_name`: Nombre de la segunda geocerca

**Retorna:**
- `fence_id`: ID de la geocerca
- `fence_name`: Nombre de la geocerca
- `geofence`: Geometría desplazada

### 1.1. `geofence_displacement_v2()`

**Propósito:** Versión mejorada que desplaza geocercas siguiendo una trayectoria predefinida.

**Parámetros adicionales:**
- `p_path`: Geometría de la línea de trayectoria

**Funcionamiento:**
1. Encuentra el punto más cercano en la trayectoria al objetivo usando `ST_ClosestPoint()`
2. Calcula el desplazamiento desde el anclaje al punto más cercano en la trayectoria
3. Aplica la traslación a las geocercas


### 2. `checkpoint_in_geofences()`

Verifica si un punto específico se encuentra dentro de un array de geocercas desplazadas.

**Parámetros:**
- `p_x`: Coordenada X del punto a verificar
- `p_y`: Coordenada Y del punto a verificar
- `geofences`: Array de geocercas desplazadas

**Retorna:**
- `fence_id`: ID de la geocerca
- `fence_name`: Nombre de la geocerca
- `status`: Estado del punto ('DENTRO' o 'FUERA')

**Funcionamiento:**
1. Crea un punto geométrico con las coordenadas proporcionadas
2. Itera sobre cada geocerca en el array
3. Usa `ST_Contains()` para determinar si el punto está dentro de la geocerca
4. Retorna el estado para cada geocerca



## Ejemplos de Uso

### 1. Desplazamiento de Geocercas con Geometrías Hardcodeadas

```sql
SELECT * FROM geofence_displacement(
    ST_GeomFromText('MultiPolygon (((2.16128734547457135 41.3512224156080137, 2.16139958632384666 41.35137955279699895, 2.16165212823471675 41.35120745016144639, 2.16153801670461965 41.35106153705738308, 2.16128734547457135 41.3512224156080137)))', 4326),
    ST_GeomFromText('MultiPolygon (((2.16141268108959528 41.35139825960521165, 2.16150060308819469 41.3515273365818814, 2.16175501567988571 41.35136271666960539, 2.16165586959635903 41.35122802765047823, 2.16141268108959528 41.35139825960521165)))', 4326),
    -- Punto de anclaje
    ST_GeomFromText('Point (2.16167270572375037 41.35138703552028261)', 4326),
    -- Nuevas coordenadas objetivo
    2.16580036295585776,41.35723946046958588,  
    1,  -- p_fence1_id
    'Geocerca A',  -- p_fence1_name
    2, -- p_fence2_id
    'Geocerca B'   -- p_fence2_name
);
```

### 2. Desplazamiento usando Datos de la Base de Datos

```sql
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
```

### 3. Verificación de Punto en Geocercas Desplazadas

```sql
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
```

### 4. Verificación Completa con Datos de Base de Datos

```sql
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
```

## Coordenadas de Prueba

El script incluye coordenadas de ejemplo para pruebas:

| Punto | Coordenadas | Descripción |
|-------|-------------|-------------|
| Origen | `2.16167270572375037, 41.35138703552028261` | Punto de anclaje original |
| Punto 2 | `2.16186445050792919, 41.35165734889896072` | Primera ubicación de prueba |
| Punto 3 | `2.16283720453498418, 41.35305661815325351` | Segunda ubicación de prueba |
| Punto 4 | `2.16580036295585776, 41.35723946046958588` | Tercera ubicación de prueba |


### Caso 3: Desplazamiento a lo largo de Trayectoria

**Características:**
- Utiliza la tabla `geofences_base_v2`
- Incluye información de trayectoria (`path_line`)
- Las geocercas se desplazan siguiendo la línea más cercana al objetivo

**Ejemplo de trayectoria:**
```sql
MultiLineString ((
    2.16166896436210898 41.35138610017986593, 
    2.16221146180027413 41.3511354289498172, 
    2.163404956164237 41.35103441218546294
))
```

## Ejemplos de Uso

### 1. Desplazamiento Básico

```sql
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
```

### 2. Verificación de Punto

```sql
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
```

### 3. Desplazamiento con Trayectoria

```sql
SELECT * FROM geofence_displacement_v2(
    -- Geometrías de las geocercas
    ST_GeomFromText('MULTIPOLYGON(...)', 4326),
    ST_GeomFromText('MULTIPOLYGON(...)', 4326),
    -- Punto de anclaje
    ST_GeomFromText('POINT(2.16167270572375037 41.35138703552028261)', 4326),
    -- Trayectoria
    ST_GeomFromText('MultiLineString ((2.16166896436210898 41.35138610017986593, 2.16221146180027413 41.3511354289498172, 2.163404956164237 41.35103441218546294))', 4326),
    -- Coordenadas objetivo
    2.16335632, 41.35098952,
    1, 'Geocerca A',
    2, 'Geocerca B'
);
```

### 4. Desplazamiento con Trayectoria con datos de Base de Datos
```sql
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
```

## Notas Importantes

- Todas las coordenadas están en el sistema de referencia WGS84 (EPSG:4326)
- Las geocercas se almacenan como MULTIPOLYGON para mayor flexibilidad
- El sistema está diseñado para manejar múltiples geocercas simultáneamente

## Mantenimiento

Para eliminar funciones existentes antes de recrearlas:

```sql
DROP FUNCTION IF EXISTS geofence_displacement(geometry, geometry, geometry, double precision, double precision, integer, text, integer, text);
DROP FUNCTION IF EXISTS geofence_displacement_v2(geometry, geometry, geometry, geometry, double precision, double precision, integer, text, integer, text);
DROP FUNCTION IF EXISTS checkpoint_in_geofences(double precision, double precision, geofence_displaced_type[]);
``` 
