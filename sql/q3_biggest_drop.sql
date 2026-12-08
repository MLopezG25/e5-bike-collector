-- Q3. Mayor bajada
-- Pregunta: las cinco mayores bajadas de bicis entre dos fotos consecutivas de la misma estación.
-- Usa: LAG. Compara solo fotos separadas cinco minutos. Tabla: sample_status.
-- Comentario: la mayor bajada son 4 bicis en cinco minutos, en Paseo das Pontes el 8 de abril a las 08:00 y en Elviña ese mismo día a las 17:20: las horas punta de la mañana y de la tarde. La condición de los cinco minutos no es un detalle: sin ella, LAG compararía también las fotos que están a un lado y a otro del hueco de la Q6 y la mayor «bajada» serían 11 bicis en la estación 4 a las 15:00 del 9 de abril, que en realidad pasaron en dos horas y cinco minutos.
WITH ordered AS (
    SELECT
        station_id,
        last_reported,
        num_bikes_available,
        LAG(num_bikes_available) OVER (PARTITION BY station_id ORDER BY last_reported) AS prev_bikes,
        LAG(last_reported) OVER (PARTITION BY station_id ORDER BY last_reported) AS prev_reported
    FROM sample_status
),
drops AS (
    SELECT
        station_id,
        last_reported,
        prev_bikes,
        num_bikes_available,
        (prev_bikes - num_bikes_available) AS drop_bikes
    FROM ordered
    WHERE prev_bikes IS NOT NULL
      AND last_reported - prev_reported = INTERVAL '5 minutes'
)
SELECT
    station_id,
    last_reported,
    prev_bikes,
    num_bikes_available,
    drop_bikes
FROM drops
ORDER BY drop_bikes DESC
LIMIT 5;

