-- Q7. Vaciadas
-- Pregunta: cuántas veces se quedó vacía cada estación (bicis en la foto anterior, ninguna en la actual), ordenadas en un ranking.
-- Usa: LAG y una función de ranking. Tabla: sample_status.
-- Comentario: Agra do Orzán es la que más veces se queda vacía (72), seguida de Riazor (66) y Elviña (64). A Falperra, que en Q2 es la que más tiempo pasa vacía, aquí es octava (52): se vacía menos veces pero tarda más en recibir bicis. Con RANK los empates comparten puesto (tres estaciones octavas) y el siguiente salta al 11.
WITH con_anterior AS (
    SELECT
        station_id,
        num_bikes_available,
        LAG(num_bikes_available) OVER (PARTITION BY station_id ORDER BY last_reported) AS bicis_antes
    FROM sample_status
),
vaciados AS (
    SELECT station_id, COUNT(*) AS veces_vaciada
    FROM con_anterior
    WHERE bicis_antes > 0 AND num_bikes_available = 0
    GROUP BY station_id
)
SELECT
    RANK() OVER (ORDER BY v.veces_vaciada DESC) AS puesto,
    v.station_id,
    st.name,
    v.veces_vaciada
FROM vaciados v
JOIN sample_stations st ON st.station_id = v.station_id
ORDER BY puesto, st.name;
