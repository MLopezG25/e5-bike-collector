-- Q5. Media móvil
-- Pregunta: para la estación 1, la media de bicis de la última hora en cada momento, por filas (ROWS) y por tiempo (RANGE), alrededor del 9 de abril a las 14:00.
-- Usa: AVG ... OVER con ROWS y con RANGE. Explica la diferencia en el comentario. Tabla: sample_status.
-- Comentario: entre las 12:55 y las 15:00 no hay fotos. Hasta ese hueco las dos medias coinciden (13 fotos en una hora). Después, ROWS sigue cogiendo las 13 últimas filas, casi todas de antes de las 12:55, y da unas 10 bicis, una media que ya no es de la última hora. RANGE solo coge lo que cae en los últimos 60 minutos: a las 15:00 solo entra esa foto (media 11) y a las 15:30 entran 7 (media 12,29). Con huecos, la media «de la última hora» es la de RANGE.
WITH medias AS (
    SELECT
        last_reported,
        num_bikes_available,
        -- Por filas: las 13 últimas fotos (la actual y las 12 anteriores), estén a la distancia que estén.
        ROUND(AVG(num_bikes_available) OVER (
            ORDER BY last_reported ROWS BETWEEN 12 PRECEDING AND CURRENT ROW), 2) AS media_rows,
        COUNT(*) OVER (
            ORDER BY last_reported ROWS BETWEEN 12 PRECEDING AND CURRENT ROW) AS fotos_rows,
        -- Por tiempo: las fotos de los últimos 60 minutos, sean cuantas sean.
        ROUND(AVG(num_bikes_available) OVER (
            ORDER BY last_reported RANGE BETWEEN INTERVAL '1 hour' PRECEDING AND CURRENT ROW), 2) AS media_range,
        COUNT(*) OVER (
            ORDER BY last_reported RANGE BETWEEN INTERVAL '1 hour' PRECEDING AND CURRENT ROW) AS fotos_range
    FROM sample_status
    WHERE station_id = '1'
)
-- Se filtra después de calcular las medias para que la ventana pueda mirar antes de las 12:30.
SELECT *
FROM medias
WHERE last_reported BETWEEN '2026-04-09 12:30+00' AND '2026-04-09 15:30+00'
ORDER BY last_reported;
