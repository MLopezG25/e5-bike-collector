# E5 · Bike collector

Miembros: **A** = Mateo López García ([@MLopezG25](https://github.com/MLopezG25)) · **B** = Isma Lens ([@ilensf](https://github.com/ilensf))

Tablero del proyecto: [E5 Bike collector](https://github.com/users/MLopezG25/projects/4) · Pull requests fusionadas: [Pull requests fusionadas](https://github.com/MLopezG25/e5-bike-collector/pulls?q=is%3Apr+is%3Amerged)

## 1. Cómo se ejecuta

Hace falta Docker con Compose. Desde la raíz del repositorio:

```powershell
docker compose up -d --build       # arranca PostgreSQL y el colector
docker compose logs -f collector   # para ver lo que va haciendo (Ctrl+C no lo para)
```

No hay que preparar nada más: el colector crea las tablas con `schema.sql` al arrancar y luego va guardando las estaciones y sus estados. La configuración está en el `environment` del `docker-compose.yml` (`GBFS_URL`, `DATABASE_URL` y `EVERY_SECONDS`).

El log se escribe a la vez en `logs/collector.log` (el directorio está montado desde el portátil) y en la salida del contenedor, así que también se puede seguir desde otra ventana:

```powershell
tail -f logs/collector.log        # o, en PowerShell: Get-Content logs/collector.log -Wait -Tail 20
```

Con `docker compose down` se para todo y **los datos siguen en el volumen `pgdata`**; solo se borran con `docker compose down -v`.

Para consultar la base desde el portátil:

```powershell
docker compose exec db psql -U bikes -d bikes
```

Los notebooks se lanzan con Jupyter desde la raíz:

```powershell
python -m venv .venv
.venv\Scripts\pip install -r requirements.txt
.venv\Scripts\jupyter notebook notebooks/E5_analysis.ipynb
```

Antes de ejecutar `E5_analysis.ipynb` tiene que estar el `db` levantado, porque conecta a `localhost:5432` con el usuario `bikes`. Si en el 5432 tienes otro PostgreSQL, páralo antes (`docker stop <nombre>`) o el `db` del compose no podrá arrancar.

Para probar sin internet, `python mock_gbfs.py` levanta un feed simulado en `http://localhost:8001/gbfs.json` (25 estaciones inventadas); el colector se lanza contra él con `GBFS_URL=http://localhost:8001/gbfs.json` (si el colector va dentro de Docker, `http://host.docker.internal:8001/gbfs.json`).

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

Todo corre con `docker compose`, que levanta dos servicios:

- **`db`**: PostgreSQL 16, con el usuario, la contraseña y la base `bikes`. Publica el puerto 5432 para poder consultarla desde el portátil. Los datos van al volumen `pgdata`, así que sobreviven a `docker compose down` (para borrarlos hay que usar `docker compose down -v`).
- **`collector`**: la imagen que construye el `Dockerfile` con `python:3.12-slim`. Copia `collector.py` y `schema.sql` y ejecuta el colector. El directorio `logs/` está montado desde el portátil, así que el log se escribe en `logs/collector.log` y se puede abrir directamente.

Los dos tienen `restart: unless-stopped`: si el colector falla o el equipo se reinicia, Docker los vuelve a levantar solo. El colector arranca antes que la base muchas veces, y por eso el código espera y reintenta la conexión cada 5 segundos en lugar de caerse; lo mismo hace si el feed no responde (reintenta cada 30 s).

El colector no para nunca por un error: cada fallo va al log y se reintenta en la ronda siguiente. El bucle de rondas pide `station_status` cada `max(EVERY_SECONDS, ttl)` segundos (300 s con el feed real, que publica `ttl` 0), inserta con `ON CONFLICT DO NOTHING` y apunta en el log una línea por ronda con las filas recibidas y las insertadas.

Las estaciones también se refrescan solas: al arrancar se leen de `station_information`, y **cada hora** el colector vuelve a pedir ese fichero y actualiza `stations` con `INSERT ... ON CONFLICT (station_id) DO UPDATE`, así que una estación nueva o un cambio de nombre, de coordenadas o de anclajes entra sin reiniciar el contenedor. Si en una ronda aparece una estación que no estaba en `station_information`, se recarga ese fichero antes de insertar; y si aun así no está, esa fila se salta y se apunta en el log, para no romper la clave foránea de `station_status`.

## 5. Comprobación de la recogida

El colector lleva guardando datos desde el **8 de diciembre a las 18:19 UTC**. El ejercicio se entrega el mismo día, así que **no hay 24 horas de recogida**: esta comprobación se hace con las horas que hay hasta la última foto de la tabla (21:56 UTC). El contenedor se queda corriendo con `restart: unless-stopped`, de modo que la serie sigue creciendo después de la entrega; lo que hay aquí es lo que estaba guardado al escribir esto.

La consulta que cuenta las instantáneas por hora:

```sql
SELECT date_trunc('hour', last_reported)       AS hora,
       count(*)                                AS instantaneas,
       count(DISTINCT station_id)              AS estaciones,
       count(*) / count(DISTINCT station_id)   AS rondas_por_estacion
FROM station_status
GROUP BY hora
ORDER BY hora;
```

Resultado:

| hora (UTC) | instantáneas | estaciones | rondas por estación |
|---|---|---|---|
| 18:00 | 158 | 79 | 2 |
| 20:00 | 790 | 79 | 10 |
| 21:00 | **948** | 79 | **12** |

Una hora completa son **12 rondas × 79 estaciones = 948 filas**. La hora 21:00 está completa, que es justo lo que se quiere ver: una hora entera sin huecos, con una ronda cada 300 s. Las otras dos están cojas y se explica por qué:

- **18:00 — solo 2 rondas.** Es la primera prueba del montaje: el colector se paró al rato de arrancar mientras comprobábamos que la base y el colector levantaban bien con Docker.
- **No aparece la hora 19:00.** Es el hueco entre esa primera prueba y el arranque definitivo.
- **20:00 — 10 rondas en vez de 12.** Las seis primeras son del código anterior (de 20:03 a 20:28, antes de fusionar el issue #6) y las cuatro siguientes del actual (de 20:31 a 20:46, después de reconstruir la imagen con el #6 dentro; en ese cambio no se perdió ninguna ronda). Faltan las de **20:51 y 20:56**, que no llegaron a hacerse: el contenedor se quedó congelado unos quince minutos (el equipo entró en suspensión) y la ronda siguiente ya es la de las 21:01:27. En el log se nota: los segundos pasan de `:08` a `:27` y **no hay líneas de arranque**, porque el proceso no murió, siguió donde estaba. Es justo el tipo de hueco que busca la Q6 en la muestra.

El final del log está en [collector_sample.log](logs/collector_sample.log), tal cual sale de `tail -n 50 logs/collector.log` (el fichero tiene menos de 50 líneas, así que sale entero): se ven los dos arranques y ese hueco de quince minutos. Ahí se ve también el refresco horario de las estaciones (`21:41:27 INFO estaciones guardadas: 79`), que es lo que se cuenta en la sección 4.


## 6. Análisis

Las consultas están en `sql/` y los resultados se ven en [E5_analysis.ipynb](notebooks/E5_analysis.ipynb). Todos los números de abajo están comprobados ejecutando las consultas con PostgreSQL.

- **Q1 (último estado).** En la última foto (domingo 12 de abril, 23:55) hay **cuatro** estaciones llenas al 100 % (Os Mallos, Obelisco, Ciudad Vieja y Oza) y **cinco** vacías (A Falperra, Castrillón, Cuatro Camiños, Eirís y Praza de Pontevedra).
- **Q2 (a menudo vacías).** A Falperra es la que más fotos acumula sin bicis (16,62 %), seguida de Palexco (16,57 %), Cuatro Camiños (16,52 %), Agra do Orzán (15,86 %) y Eirís (15,76 %). Sin empates, `RANK` numera del 1 al 5 sin huecos.
- **Q3 (mayor bajada).** Lo máximo que baja una estación en cinco minutos son 4 bicis: Paseo das Pontes el 8 de abril a las 08:00 y Elviña ese mismo día a las 17:20. Si no se filtra por “cinco minutos exactos”, `LAG` compara fotos a un lado y otro del hueco de la Q6 y aparece una bajada falsa de 11 bicis.
- **Q4 (perfil diario).** Entre semana el mínimo de bicis está a las 9 (36,4 %) y el máximo a las 19 (63,6 %); el fin de semana el mínimo se retrasa a las 6 (38,2 %) y el máximo llega a las 18 (60,1 %).
- **Q5 (media móvil).** El 9 de abril hay un hueco de 12:55 a 15:00. A las 15:00 la media por filas vale 9,62 (usa 13 fotos, casi todas de antes del hueco) y la media por tiempo vale 11,00 (solo la foto de esa hora). A las 15:30, `RANGE` ya usa 7 fotos y da 12,29. Con huecos, la media “de la última hora” de verdad es la de `RANGE`.
- **Q6 (huecos).** Un único hueco de más de diez minutos: del 9 de abril 12:55 al 15:00, **2 h 05 min** sin guardar nada, o sea **24 rondas perdidas** (las de 13:00 a 14:55). Cuadra con la Q5.
- **Q7 (vaciadas).** Agra do Orzán es la que más veces se queda sin bicis (72), seguida de Riazor (66) y Elviña (64). A Falperra, la que más tiempo pasa vacía en la Q2, aquí es octava (52): se vacía menos veces pero tarda más en recibir bicis. Hay empate triple en el puesto 8, así que el siguiente salta al 11.
- **Preguntas propias (Q8a y Q8b).** No usan la muestra sino `station_status`, los datos del colector. La **8a** (A) mide cuánto rato aguanta vacía una estación y a qué hora empiezan los vaciados, numerando cada tramo con un acumulado (`SUM ... OVER`): **Cantons - Alameda es la que más aguanta, un solo tramo de más de una hora sin bicis**, mientras que Plaza de Portugal es la que más veces se vacía pero se rellena en unos veinte minutos. La **8b** (B) cuenta la rotación de cada estación (bicis que entran y salen con `LAG`) y quién gana o pierde bicis: **en los 30 minutos que recogió B (22:03–22:33 hora local) se movieron 55 de las 79 estaciones; Plaza de Tabacos es la de más rotación (17 movimientos, casi todos salidas) y Parque del Agra es la que más gana (+6 bicis)**.

  Como cada miembro recoge sus propios datos, el notebook está ejecutado con los datos de A: las tablas de la 8a y de la 8b salen de su `station_status`. El comentario de la 8b interpreta los 30 minutos recogidos por B, no los de esa ejecución.

## 7. Uso de la IA

Hemos usado **Cline** (un asistente de programación con Claude), y **Claude Code** en el caso de B. En concreto, para:

- escribir la primera versión de `collector.py` y de `schema.sql`, y repasar la sintaxis de las funciones de ventana (`ROW_NUMBER`, `RANK`, `LAG`, `SUM` como acumulado) antes de usarlas;
- entender el feed GBFS (el índice `gbfs.json`, el `ttl`, qué campos trae cada fichero) y como ayuda en la programación del colector y de las consultas;
- corregir detalles de conexión de SQLAlchemy con PostgreSQL y del manejo de `timestamptz`;
- revisar el texto del README.

**Cómo lo hemos comprobado nosotros** (nada se ha subido sin ejecutarlo antes):

- `schema.sql` ejecutado **dos veces seguidas** en un PostgreSQL 16: la segunda pasada solo da `NOTICE ... already exists`.
- El colector lanzado contra `mock_gbfs.py`: una ronda cada `max(EVERY_SECONDS, ttl)`, una línea de log por ronda; con el mock parado apunta el error y sigue vivo, al volver se recupera solo; con la base caída reintenta en vez de petar; y con una estación que no está en `station_information` se salta esa fila en vez de romper la clave foránea.
- La muestra cargada dos veces: **49 740 filas** la primera vez y **0** la segunda (el CSV trae 49 780 con 40 repetidas a propósito).
- Las siete consultas ejecutadas contra la muestra en PostgreSQL, y las dos preguntas propias contra la tabla `station_status` del colector: los números del apartado 6 son los que devuelven.
- Un ensayo de fusión de todas las ramas antes de cada pull request y los notebooks ejecutados de principio a fin (*Restart & Run All*) antes de entregar.

El asistente no decide por nosotros: cada consulta y cada trozo del colector los hemos leído y probado antes de aprobarlo en la revisión. En la Q3, por ejemplo, el comentario no avisaba de que sin el filtro de cinco minutos `LAG` compara fotos separadas por el hueco de la Q6; lo vimos al ejecutar la consulta sin ese filtro.

## 8. Evidencias

| Apartado | Dónde se ve |
|---|---|
| Feed explorado | [Sección 2](#2-el-feed) · [E5_explore_feed.ipynb](notebooks/E5_explore_feed.ipynb) |
| Tablas y clave primaria | [schema.sql](schema.sql) · [sección 3](#3-las-tablas) |
| Colector | [collector.py](collector.py) · [collector_sample.log](logs/collector_sample.log) |
| Docker | [Sección 4](#4-docker) · [docker-compose.yml](docker-compose.yml) · [Dockerfile](Dockerfile) |
| 24 horas de recogida | [Sección 5](#5-comprobación-de-la-recogida) (instantáneas por hora) |
| Carga idempotente | [E5_analysis.ipynb](notebooks/E5_analysis.ipynb), sección 1 (segunda carga: 0 filas) |
| Preguntas 1–8 | [sql/](sql/) · [E5_analysis.ipynb](notebooks/E5_analysis.ipynb), sección 2 |
| Colaboración | [Tablero](https://github.com/users/MLopezG25/projects/4) · [Pull requests fusionadas](https://github.com/MLopezG25/e5-bike-collector/pulls?q=is%3Apr+is%3Amerged) |
