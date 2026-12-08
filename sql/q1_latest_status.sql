-- Q1. Último estado
-- Pregunta: para cada estación, su última foto con el nombre y el porcentaje de la estación que está llena.
-- Usa: ROW_NUMBER. Tablas: sample_status, sample_stations.
-- Comentario: la última foto es la del domingo 12 de abril a las 23:55. Hay cuatro estaciones llenas al 100 % (Os Mallos, Obelisco, Ciudad Vieja y Oza) y cinco vacías (A Falperra, Castrillón, Cuatro Camiños, Eirís y Praza de Pontevedra); el resto se reparte entre el 6,25 % de Abente y Lago y el 77,27 % de Riazor. ROW_NUMBER, ordenado por last_reported de más reciente a más antigua dentro de cada estación, deja una sola fila por estación (la última) sin necesidad de subconsultas con MAX.
WITH ranked AS (
    SELECT
        s.station_id,
        st.name,
        s.last_reported,
        s.num_bikes_available,
        st.capacity,
        ROW_NUMBER() OVER (PARTITION BY s.station_id ORDER BY s.last_reported DESC) AS rn
    FROM sample_status s
    JOIN sample_stations st ON st.station_id = s.station_id
)
SELECT
    station_id,
    name,
    last_reported,
    num_bikes_available,
    capacity,
    ROUND(100.0 * num_bikes_available / NULLIF(capacity, 0), 2) AS pct_full
FROM ranked
WHERE rn = 1
ORDER BY station_id;

