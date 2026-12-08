# E5 · Bike collector

Members: **A** = Mateo López García ([@MLopezG25](https://github.com/MLopezG25)) · **B** = Isma Lens ([@ilensf](https://github.com/ilensf))

Project board: [E5 Bike collector](https://github.com/users/MLopezG25/projects/4) · Merged pull requests: [Merged pull requests](https://github.com/MLopezG25/e5-bike-collector/pulls?q=is%3Apr+is%3Amerged)

## 1. How to run

(Steps to start PostgreSQL and the collector with Docker, and to run the notebooks. Someone who has never seen the project must be able to follow them.)

## 2. The feed

El feed se lee por auto-discovery: el collector descarga `gbfs.json` y saca de ahí las URLs de `station_information` y `station_status`. El detalle está en [E5_explore_feed.ipynb](notebooks/E5_explore_feed.ipynb).

| Field | File | Meaning | Stored in |
|---|---|---|---|
| `station_id` | both | Identificador de la estación (texto, en el feed real es un hash). Une los dos ficheros. | `stations` y `station_status` (clave) |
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
- **`ttl`:** 0 en los tres ficheros del feed real: el feed no fija un tiempo mínimo entre peticiones, así que manda nuestro intervalo de 300 s (el collector espera `max(EVERY_SECONDS, ttl)`). El feed simulado usa `ttl` = 60.
- **Lo sorprendente:** en el feed real todas las estaciones tienen el mismo `last_reported` (es el momento en que Citybikes leyó el sistema, no un informe de cada estación). En varias estaciones bicis + anclajes libres no suma la capacidad: hay anclajes o bicis fuera de servicio que no cuentan como disponibles.

## 3. Tables

(The tables of `schema.sql` and **why** you chose the primary key of `station_status`.)

## 4. Docker

(How the collector runs in Docker, what happens after an error or a reboot, where the data and the log are.)

## 5. 24-hour check

(The query that counts snapshots per hour, its result as a table, and the explanation of any hour with fewer rows than expected. The end of the log is in `logs/collector_sample.log`.)

## 6. Analysis

(One or two lines per question with the main result. The queries are in `sql/` and the results in `notebooks/E5_analysis.ipynb`.)

## 7. Use of AI

(Tools you used, for what, and how you checked the results.)

## 8. Evidence

| Item | Where it can be seen |
|---|---|
| Feed explored | Section 2 · [E5_explore_feed.ipynb](notebooks/E5_explore_feed.ipynb) |
| Tables and primary key | [schema.sql](schema.sql) · section 3 |
| Collector | [collector.py](collector.py) · [collector_sample.log](logs/collector_sample.log) |
| Docker | Section 4 |
| 24 hours of collection | Section 5 |
| Idempotent load | [E5_analysis.ipynb](notebooks/E5_analysis.ipynb), section 1 |
| Questions 1–8 | [sql/](sql/) · [E5_analysis.ipynb](notebooks/E5_analysis.ipynb), section 2 |
| Collaboration | (link to the board) · (link to the merged pull requests) |
