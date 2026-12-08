-- Q8b. Pregunta propia de B (individual)
-- Pregunta: ¿cuál es el periodo seguido más largo que ha pasado cada estación sin bicis, y cuándo fue? (las 10 estaciones con la racha más larga)
-- Usa: LAG para marcar dónde empieza cada racha vacía y SUM(...) OVER como suma acumulada para numerar las rachas (técnica «gaps and islands»); después ROW_NUMBER para quedarse con la racha más larga de cada estación. Hace falta una función ventana porque cada foto se compara con la anterior de la misma estación. Tabla: station_status.
-- Comentario: con 30 minutos de datos propios (8 de diciembre, de 22:03 a 22:33 hora local, una ronda por minuto), 8 de las 79 estaciones se quedaron sin bicis en algún momento. Cantons - Alameda y Plaza De Pontevedra estuvieron vacías las 31 fotos, y Plaza de Portugal 30 de 31: su racha real es más larga de lo que se ve, porque ya estaban vacías al empezar y seguían así al acabar. En Puerto - Palexco, Obelisco, Puerta Real y Paseo de Los Puentes la racha duró entre 11 y 14 minutos y terminó cuando alguien devolvió una bici. Casi todas son estaciones del centro: un martes por la noche la gente se lleva las bicis del centro hacia casa y nadie las repone hasta la mañana. Con tan poco tiempo la duración está limitada a 30 minutos; con más horas la misma consulta mostraría rachas completas.
WITH marcadas AS (
    SELECT
        station_id,
        last_reported,
        num_bikes_available = 0 AS vacia,
        -- Empieza una racha nueva si la estación pasa a estar vacía
        -- o si hay un hueco de más de 10 minutos desde la foto anterior.
        CASE WHEN num_bikes_available = 0
              AND (LAG(num_bikes_available) OVER w > 0
                   OR LAG(num_bikes_available) OVER w IS NULL
                   OR last_reported - LAG(last_reported) OVER w > INTERVAL '10 minutes')
             THEN 1 ELSE 0 END AS empieza
    FROM station_status
    WINDOW w AS (PARTITION BY station_id ORDER BY last_reported)
),
numeradas AS (
    -- La suma acumulada de los inicios da el mismo número a todas las fotos de una racha.
    SELECT *, SUM(empieza) OVER (PARTITION BY station_id ORDER BY last_reported) AS racha
    FROM marcadas
),
rachas AS (
    SELECT
        station_id,
        racha,
        MIN(last_reported) AS vacia_desde,
        MAX(last_reported) AS vacia_hasta,
        MAX(last_reported) - MIN(last_reported) AS duracion,
        COUNT(*) AS fotos
    FROM numeradas
    WHERE vacia
    GROUP BY station_id, racha
),
mas_larga AS (
    SELECT *, ROW_NUMBER() OVER (PARTITION BY station_id ORDER BY duracion DESC, vacia_desde) AS rn
    FROM rachas
)
SELECT m.station_id, s.name, m.vacia_desde, m.vacia_hasta, m.duracion, m.fotos
FROM mas_larga m
JOIN stations s USING (station_id)
WHERE m.rn = 1
ORDER BY m.duracion DESC
LIMIT 10;
