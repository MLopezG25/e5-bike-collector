-- Q2. A menudo vacías
-- Pregunta: las cinco estaciones con mayor porcentaje de fotos sin bicis.
-- Usa: RANK. Explica en el comentario qué pasa con los empates. Tablas: sample_status, sample_stations.
-- Comentario: A Falperra es la que más veces aparece sin bicis (16,62 % de sus fotos), seguida de Palexco (16,57 %) y Cuatro Camiños (16,52 %); entre las cinco primeras no hay empates, así que RANK numera del 1 al 5 sin huecos. Con RANK, dos estaciones empatadas comparten puesto y el siguiente número se salta (1, 2, 3, 4, 5, 5, 7...); con este LIMIT 5 se perdería una de las empatadas, así que si hubiese empate habría que filtrar por ranking <= 5 (o quitar el LIMIT) para verlas todas.
WITH empty_counts AS (
    SELECT
        station_id,
        COUNT(*) FILTER (WHERE num_bikes_available = 0) AS empty_snaps,
        COUNT(*) AS total_snaps
    FROM sample_status
    GROUP BY station_id
),
pct_empty AS (
    SELECT
        station_id,
        ROUND(100.0 * empty_snaps / NULLIF(total_snaps, 0), 2) AS pct_empty
    FROM empty_counts
)
SELECT
    p.station_id,
    st.name,
    p.pct_empty,
    RANK() OVER (ORDER BY p.pct_empty DESC) AS ranking
FROM pct_empty p
JOIN sample_stations st ON st.station_id = p.station_id
ORDER BY ranking
LIMIT 5;

