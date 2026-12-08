-- Q8a. Pregunta propia de A (issue #10)
-- Pregunta: cuando una estación se queda sin bicis, ¿cuánto rato sigue vacía y a qué hora del día empiezan los vaciados? Quiero distinguir la estación que se vacía muchas veces un momento de la que se queda seca y tarda en recuperarse.
-- Usa: SUM como función de ventana para numerar cada tramo de fotos seguidas sin bicis (una «isla») y MIN/MAX para medirlo; después AVG por estación. Tabla: station_status (los datos de mi colector).
-- Comentario: lo que más llama la atención no es la frecuencia sino el rato. Cantons - Alameda se vació una sola vez y su tramo es el más largo de la tabla: más de una hora seguida sin una sola bici. Praza de Ourense, Plaza De Pontevedra y Paseo de Los Puentes acumulan tramos de más de media hora (el peor de Plaza De Pontevedra pasa de una hora). Plaza de Portugal es la que más veces se queda sin bicis, pero se recupera en unos veinte minutos de media: se vacía mucho y se rellena pronto, justo al revés que Cantons - Alameda. Todos los vaciados que tenemos empiezan entre las 19:00 y las 21:00, que es la franja que llevamos recogida. Ojo, la medida se queda corta: se cuenta entre la primera y la última foto vacía, no hasta la ronda en la que vuelven las bicis, así que hay que sumarle hasta 5 minutos (el intervalo del colector).
WITH fotos AS (
    -- 1 si la foto tiene bicis, 0 si está vacía. El acumulado de esta columna numera
    -- cada tramo: todas las fotos vacías seguidas comparten el mismo número.
    SELECT
        station_id,
        last_reported,
        num_bikes_available,
        SUM(CASE WHEN num_bikes_available > 0 THEN 1 ELSE 0 END)
            OVER (PARTITION BY station_id ORDER BY last_reported
                  ROWS BETWEEN UNBOUNDED PRECEDING AND CURRENT ROW) AS tramo
    FROM station_status
),
tramos_vacios AS (
    -- Un tramo vacío = la estación se quedó sin bicis y siguió así en las fotos siguientes.
    SELECT
        station_id,
        tramo,
        min(last_reported) AS desde,
        max(last_reported) AS hasta,
        count(*)           AS fotos_vacio
    FROM fotos
    WHERE num_bikes_available = 0
    GROUP BY station_id, tramo
),
resumen AS (
    SELECT
        v.station_id,
        count(*)                                                      AS veces_vacia,
        round(avg(EXTRACT(EPOCH FROM (v.hasta - v.desde)) / 60.0), 1)  AS minutos_medios,
        round(max(EXTRACT(EPOCH FROM (v.hasta - v.desde)) / 60.0), 1)  AS minutos_peor_tramo,
        round(avg(EXTRACT(hour FROM v.desde)), 1)                       AS hora_media_del_vaciado
    FROM tramos_vacios v
    GROUP BY v.station_id
)
SELECT
    r.station_id,
    s.name,
    r.veces_vacia,
    r.minutos_medios,
    r.minutos_peor_tramo,
    r.hora_media_del_vaciado
FROM resumen r
JOIN stations s ON s.station_id = r.station_id
ORDER BY r.minutos_medios DESC NULLS LAST, r.veces_vacia DESC;

