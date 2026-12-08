"""Colector del feed GBFS de BiciCoruña.

Lee la configuración de las variables de entorno, espera a que la base de datos
esté lista, saca las URLs del feed desde gbfs.json y guarda las estaciones.
Después hace una ronda de station_status cada max(EVERY_SECONDS, ttl) segundos,
refresca las estaciones una vez por hora y no se detiene nunca por un error.
"""

import logging
import os
import time
from datetime import datetime, timezone
from pathlib import Path

import requests
from sqlalchemy import create_engine, text

GBFS_URL = os.getenv("GBFS_URL", "https://api.citybik.es/gbfs/2/bicicorunha/gbfs.json")
DATABASE_URL = os.getenv("DATABASE_URL", "postgresql+psycopg2://bikes:bikes@localhost:5432/bikes")
EVERY_SECONDS = int(os.getenv("EVERY_SECONDS", "300"))

USER_AGENT = "e5-bike-collector/1.0 (SBD UD2)"
TIMEOUT = 20
REFRESH_STATIONS_SECONDS = 3600   # station_information se vuelve a leer una vez por hora
RETRY_SECONDS = 30                # espera tras un error antes de la siguiente ronda

# El esquema está en schema.sql, al lado de este fichero.
SCHEMA_FILE = Path(__file__).with_name("schema.sql")


def setup_log():
    Path("logs").mkdir(exist_ok=True)
    log = logging.getLogger("collector")
    log.setLevel(logging.INFO)
    formato = logging.Formatter("%(asctime)s %(levelname)s %(message)s", "%Y-%m-%d %H:%M:%S")
    for handler in (logging.FileHandler("logs/collector.log", encoding="utf-8"),
                    logging.StreamHandler()):
        handler.setFormatter(formato)
        log.addHandler(handler)
    return log


def wait_for_db(log):
    """La base de datos tarda en arrancar, así que esperamos en vez de petar."""
    while True:
        try:
            engine = create_engine(DATABASE_URL, pool_pre_ping=True)
            with engine.connect() as conn:
                conn.execute(text("SELECT 1"))
            log.info("conectado a la base de datos")
            return engine
        except Exception as error:
            log.warning("base de datos no disponible (%s), reintento en 5 s", error)
            time.sleep(5)


def get_json(url):
    respuesta = requests.get(url, headers={"User-Agent": USER_AGENT}, timeout=TIMEOUT)
    respuesta.raise_for_status()
    return respuesta.json()


def feed_urls(log):
    """Las URLs se leen del índice gbfs.json, no se copian en el código."""
    datos = get_json(GBFS_URL)
    idioma = next(iter(datos["data"]))   # el primer idioma que publique el feed
    feeds = {feed["name"]: feed["url"] for feed in datos["data"][idioma]["feeds"]}
    log.info("feeds del índice: %s", ", ".join(sorted(feeds)))
    return feeds, datos.get("ttl", 60)


def create_tables(engine, log):
    conexion = engine.raw_connection()
    try:
        with conexion.cursor() as cursor:
            cursor.execute(SCHEMA_FILE.read_text(encoding="utf-8"))
        conexion.commit()
    finally:
        conexion.close()
    log.info("tablas creadas o ya existentes")


def save_stations(engine, estaciones, log):
    sql = text("""
        INSERT INTO stations (station_id, name, lat, lon, capacity)
        VALUES (:station_id, :name, :lat, :lon, :capacity)
        ON CONFLICT (station_id) DO UPDATE
        SET name = EXCLUDED.name, lat = EXCLUDED.lat,
            lon = EXCLUDED.lon, capacity = EXCLUDED.capacity
    """)
    with engine.begin() as conn:
        conn.execute(sql, estaciones)
    log.info("estaciones guardadas: %d", len(estaciones))


def load_stations(engine, feeds, log):
    """Lee station_information, la guarda y devuelve el conjunto de station_id conocidos."""
    estaciones = get_json(feeds["station_information"])["data"]["stations"]
    save_stations(engine, estaciones, log)
    return {str(e["station_id"]) for e in estaciones}


def status_rows(estado):
    """Pasa las estaciones de station_status a filas de la tabla station_status."""
    return [{
        "station_id": str(e["station_id"]),
        "last_reported": datetime.fromtimestamp(e["last_reported"], tz=timezone.utc),
        "num_bikes_available": e["num_bikes_available"],
        "num_docks_available": e["num_docks_available"],
        # el mock manda 1/0 y el feed real true/false: la columna es BOOLEAN
        "is_renting": bool(e["is_renting"]),
        "is_returning": bool(e["is_returning"]),
    } for e in estado]


def save_status(engine, filas):
    """Inserta la ronda; las fotos que ya estaban (misma clave) se descartan. Devuelve las insertadas."""
    if not filas:
        return 0
    sql = text("""
        INSERT INTO station_status (station_id, last_reported, num_bikes_available,
                                    num_docks_available, is_renting, is_returning)
        VALUES (:station_id, :last_reported, :num_bikes_available,
                :num_docks_available, :is_renting, :is_returning)
        ON CONFLICT (station_id, last_reported) DO NOTHING
        RETURNING station_id
    """)
    with engine.begin() as conn:
        return sum(len(conn.execute(sql, fila).fetchall()) for fila in filas)


def collect_round(engine, feeds, conocidas, log):
    """Una ronda: pide station_status, la guarda y devuelve el ttl del fichero."""
    datos = get_json(feeds["station_status"])
    filas = status_rows(datos["data"]["stations"])

    # station_status tiene una clave foránea a stations: si aparece una estación nueva,
    # se recargan las estaciones antes de insertar; si aun así no está, se salta esa fila.
    nuevas = {f["station_id"] for f in filas} - conocidas
    if nuevas:
        log.warning("estaciones desconocidas %s: recargo station_information", sorted(nuevas))
        conocidas |= load_stations(engine, feeds, log)
        saltadas = [f for f in filas if f["station_id"] not in conocidas]
        if saltadas:
            log.warning("salto %d filas de estaciones que no están en station_information", len(saltadas))
            filas = [f for f in filas if f["station_id"] in conocidas]

    insertadas = save_status(engine, filas)
    log.info("ronda: %d filas recibidas, %d insertadas", len(datos["data"]["stations"]), insertadas)
    return datos.get("ttl", 0)


def main():
    log = setup_log()
    log.info("arrancando el colector con el feed %s", GBFS_URL)

    engine = wait_for_db(log)
    create_tables(engine, log)

    while True:
        try:
            feeds, ttl = feed_urls(log)
            conocidas = load_stations(engine, feeds, log)
            log.info("arranque terminado: %d estaciones, ttl %s s", len(conocidas), ttl)
            break
        except Exception as error:
            log.error("no pude cargar el feed (%s), reintento en %d s", error, RETRY_SECONDS)
            time.sleep(RETRY_SECONDS)

    ultima_recarga = time.monotonic()
    while True:
        inicio = time.monotonic()
        try:
            if inicio - ultima_recarga >= REFRESH_STATIONS_SECONDS:
                feeds, _ = feed_urls(log)
                conocidas = load_stations(engine, feeds, log)
                ultima_recarga = inicio
            ttl = collect_round(engine, feeds, conocidas, log)
            espera = max(EVERY_SECONDS, ttl)
        except Exception as error:
            # Nunca se detiene: se apunta el error y se vuelve a intentar en la siguiente ronda.
            log.error("ronda fallida (%s: %s), reintento en %d s",
                      type(error).__name__, error, RETRY_SECONDS)
            espera = RETRY_SECONDS
        # Se descuenta lo que tardó la ronda para que las fotos queden cada EVERY_SECONDS.
        time.sleep(max(0, espera - (time.monotonic() - inicio)))


if __name__ == "__main__":
    main()
