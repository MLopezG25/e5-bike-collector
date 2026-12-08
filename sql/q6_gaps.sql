-- Q6. Huecos
-- Pregunta: los periodos en que el colector no guardó nada durante más de diez minutos, con inicio, fin y duración.
-- Usa: LAG. Tabla: sample_status.
-- Comentario: hay un único hueco, el 9 de abril de 12:55 a 15:00 (UTC): 2 h 05 min sin guardar nada, unas 24 rondas perdidas. El resto de la semana el colector guardó una foto cada cinco minutos sin fallar.
WITH rondas AS (
    -- Una fila por ronda del colector: basta con los momentos distintos, sin mirar la estación.
    SELECT DISTINCT last_reported
    FROM sample_status
),
con_anterior AS (
    SELECT
        LAG(last_reported) OVER (ORDER BY last_reported) AS inicio,
        last_reported AS fin
    FROM rondas
)
SELECT
    inicio,
    fin,
    fin - inicio AS duracion
FROM con_anterior
WHERE fin - inicio > INTERVAL '10 minutes'
ORDER BY inicio;
