-- Q8b. Pregunta propia de B (individual)
-- Pregunta: ¿qué estaciones tienen más rotación, es decir, cuántas bicis entran y salen en total, y en cuáles entran más de las que salen o al revés? (las 10 primeras)
-- Usa: LAG para comparar cada foto con la anterior de la misma estación (solo si están a 10 minutos o menos, para no sumar lo que cambió durante un hueco de la recogida) y RANK para ordenar las estaciones por rotación. Hace falta una función ventana porque las entradas y salidas no están en el feed: salen de la diferencia entre fotos consecutivas. Tabla: station_status.
-- Comentario: con 30 minutos de datos propios (martes 8 de diciembre, de 22:03 a 22:33 hora local, una ronda por minuto), 55 de las 79 estaciones cambiaron alguna vez y en total se contaron 113 entradas y 91 salidas. Plaza de Tabacos es la de más rotación (17 movimientos) y casi todo son salidas: pasó de 18 a 9 bicis entre las 22:23 y las 22:29, más de una bici por minuto durante 6 minutos seguidos. Parque del Agra es lo contrario: recibe 9 bicis y solo salen 3. Con RANK hay empates (dos quintas y cuatro octavas), por eso salen 11 filas. La cifra es un mínimo: si en el mismo minuto sale una bici y entra otra, la foto no cambia y LAG no lo ve.
WITH cambios AS (
    SELECT
        station_id,
        num_bikes_available - LAG(num_bikes_available) OVER w AS cambio,
        last_reported - LAG(last_reported) OVER w AS desde_anterior
    FROM station_status
    WINDOW w AS (PARTITION BY station_id ORDER BY last_reported)
),
por_estacion AS (
    SELECT
        station_id,
        SUM(GREATEST(cambio, 0))  AS entradas,   -- subidas: bicis devueltas
        SUM(GREATEST(-cambio, 0)) AS salidas,    -- bajadas: bicis alquiladas
        SUM(ABS(cambio))          AS rotacion,
        COUNT(*) FILTER (WHERE cambio <> 0) AS fotos_con_cambio
    FROM cambios
    WHERE cambio IS NOT NULL
      AND desde_anterior <= INTERVAL '10 minutes'
    GROUP BY station_id
),
ranking AS (
    SELECT *, RANK() OVER (ORDER BY rotacion DESC) AS puesto
    FROM por_estacion
)
SELECT
    r.puesto,
    s.name,
    s.capacity,
    r.entradas,
    r.salidas,
    r.entradas - r.salidas AS balance,
    r.rotacion,
    r.fotos_con_cambio
FROM ranking r
JOIN stations s USING (station_id)
WHERE r.puesto <= 10
ORDER BY r.puesto, s.name;
