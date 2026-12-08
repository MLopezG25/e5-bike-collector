# E5 · Bike collector

Miembros: **A** = Mateo López García ([@MLopezG25](https://github.com/MLopezG25)) · **B** = Isma Lens ([@ilensf](https://github.com/ilensf))

Tablero del proyecto: [E5 Bike collector](https://github.com/users/MLopezG25/projects/4) · Pull requests fusionadas: [Pull requests fusionadas](https://github.com/MLopezG25/e5-bike-collector/pulls?q=is%3Apr+is%3Amerged)

## 1. Cómo se ejecuta

(Pendiente: los pasos para arrancar PostgreSQL y el colector con Docker y para lanzar los notebooks, de forma que alguien que no haya visto el proyecto pueda seguirlos.)

## 2. El feed

El feed se lee por descubrimiento automático: el colector descarga `gbfs.json` y saca de ahí las URLs de `station_information` y `station_status`. El detalle está en [E5_explore_feed.ipynb](notebooks/E5_explore_feed.ipynb).

| Campo | Fichero | Significado | Se guarda en |
|---|---|---|---|
| `station_id` | los dos | Identificador de la estación (texto, en el feed real es un hash). Une los dos ficheros. | `stations` y `station_status` (clave) |
| `name` | station_information | Nombre de la estación | `stations` |
| `lat`, `lon` | station_information | Coordenadas (grados WGS84) | `stations` |
| `capacity` | station_information | Número total de anclajes de la estación | `stations` |
| `address`, `post_code`, `rental_methods`, `rental_uris` | station_information | Dirección, código postal, formas de pago y enlaces a la app | no se guardan |
| `num_bikes_available` | station_status | Bicis disponibles para alquilar ahora | `station_status` |
| `num_docks_available` | station_status | Anclajes libres para devolver una bici | `station_status` |
| `vehicle_types_available` | station_status | Bicis por tipo (mecánica / eléctrica) | no se guarda |
| `is_installed` | station_status | La estación está instalada | no se guarda |
| `is_renting` | station_status | Se pueden sacar bicis | `station_status` |
| `is_returning` | station_status | Se pueden devolver bicis | `station_status` |
| `last_reported` | station_status | Momento (Unix, UTC) del último informe de la estación | `station_status` (clave, como `timestamptz`) |

- **Número de estaciones:** 79 (25 en el feed simulado de `mock_gbfs.py`).
- **`ttl`:** 0 en los tres ficheros del feed real: el feed no fija un tiempo mínimo entre peticiones, así que manda nuestro intervalo de 300 s (el colector espera `max(EVERY_SECONDS, ttl)`). El feed simulado usa `ttl` = 60.
- **Lo sorprendente:** en el feed real todas las estaciones tienen el mismo `last_reported` (es el momento en que Citybikes leyó el sistema, no un informe de cada estación). En varias estaciones bicis + anclajes libres no suma la capacidad: hay anclajes o bicis fuera de servicio que no cuentan como disponibles.

## 3. Las tablas

El esquema está en [schema.sql](schema.sql). Todo va con `CREATE TABLE IF NOT EXISTS`, así que se puede ejecutar las veces que haga falta.

`stations` es una fila por estación, con `station_id` de clave.

`station_status` es una fila por estación y momento, y la clave es `(station_id, last_reported)`. En el feed real todas las estaciones tienen el mismo `last_reported` en cada descarga (es el momento en que Citybikes leyó el sistema, no un informe por estación). Cada ronda guarda una foto nueva de todas las estaciones con ese `last_reported`; si dos rondas caen en el mismo instante, `ON CONFLICT DO NOTHING` descarta la segunda sin error, de modo que no se guarda dos veces la misma foto. Si la clave fuese solo `station_id`, cada ronda machacaría la anterior y se perdería el histórico. Un `id` autoincremental no me valía: la base no detectaría esos duplicados y habría que comprobarlos a mano antes de insertar.

`last_reported` va como `timestamptz` y no como número, como pide el enunciado.

## 4. Docker

(Pendiente: cómo corre el colector en Docker, qué pasa si hay un error o se reinicia el equipo, y dónde quedan los datos y el log.)

## 5. Comprobación de 24 horas

(Pendiente: la consulta que cuenta las instantáneas por hora, el resultado en una tabla y la explicación de las horas con menos filas de las esperadas. El final del log está en `logs/collector_sample.log`.)

## 6. Análisis

(Pendiente: una o dos líneas por pregunta con el resultado principal. Las consultas están en `sql/` y los resultados en `notebooks/E5_analysis.ipynb`.)

## 7. Uso de la IA

(Pendiente: qué herramientas hemos usado, para qué, y cómo hemos comprobado los resultados.)

## 8. Evidencias

| Apartado | Dónde se ve |
|---|---|
| Feed explorado | Sección 2 · [E5_explore_feed.ipynb](notebooks/E5_explore_feed.ipynb) |
| Tablas y clave primaria | [schema.sql](schema.sql) · sección 3 |
| Colector | [collector.py](collector.py) · [collector_sample.log](logs/collector_sample.log) |
| Docker | Sección 4 |
| 24 horas de recogida | Sección 5 |
| Carga idempotente | [E5_analysis.ipynb](notebooks/E5_analysis.ipynb), sección 1 |
| Preguntas 1–8 | [sql/](sql/) · [E5_analysis.ipynb](notebooks/E5_analysis.ipynb), sección 2 |
| Colaboración | [Tablero](https://github.com/users/MLopezG25/projects/4) · [Pull requests fusionadas](https://github.com/MLopezG25/e5-bike-collector/pulls?q=is%3Apr+is%3Amerged) |
