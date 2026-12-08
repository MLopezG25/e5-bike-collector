-- Q4. Perfil diario
-- Pregunta: el porcentaje medio de bicis disponibles para cada hora del día, entre semana y en fin de semana, en dos columnas.
-- Usa: EXTRACT(hour ...), EXTRACT(isodow ...). Tablas: sample_status, sample_stations.
-- Comentario: entre semana el mínimo de bicis está a las 9 de la mañana (36,4 %), que es cuando la gente llega al trabajo, y el máximo a las 19 (63,6 %). El fin de semana el mínimo se retrasa a las 6 (38,2 %) y el máximo llega a las 18 (60,1 %): los dos picos de uso se mueven unas horas y la curva es más plana.
WITH hourly AS (
    SELECT
        EXTRACT(HOUR FROM s.last_reported) AS hour_of_day,
        CASE WHEN EXTRACT(ISODOW FROM s.last_reported) < 6 THEN 'weekday' ELSE 'weekend' END AS day_type,
        ROUND(100.0 * s.num_bikes_available / NULLIF(st.capacity, 0), 4) AS pct_available
    FROM sample_status s
    JOIN sample_stations st ON st.station_id = s.station_id
)
SELECT
    hour_of_day,
    ROUND(AVG(pct_available) FILTER (WHERE day_type = 'weekday'), 2) AS weekday_avg_pct,
    ROUND(AVG(pct_available) FILTER (WHERE day_type = 'weekend'), 2) AS weekend_avg_pct
FROM hourly
GROUP BY hour_of_day
ORDER BY hour_of_day;

