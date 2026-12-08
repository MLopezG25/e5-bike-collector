"""Colector del feed GBFS de BiciCoruña.

Lee la configuración de las variables de entorno, espera a que la base de datos
esté lista, saca las URLs del feed desde gbfs.json y guarda las estaciones.
Las rondas de station_status las añade aparte el issue #6.
"""

import logging
import os
import time
from pathlib import Path

import requests
from sqlalchemy import create_engine, text

GBFS_URL = os.getenv("GBFS_URL", "https://api.citybik.es/gbfs/2/bicicorunha/gbfs.json")
DATABASE_URL = os.getenv("DATABASE_URL", "postgresql+psycopg2://bikes:bikes@localhost:5432/bikes")
EVERY_SECONDS = int(os.getenv("EVERY_SECONDS", "300"))

USER_AGENT = "e5-bike-collector/1.0 (SBD UD2)"
TIMEOUT = 20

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
    feeds = {feed["name"]: feed["url"] for feed in datos["data"]["en"]["feeds"]}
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


def main():
    log = setup_log()
    log.info("arrancando el colector con el feed %s", GBFS_URL)

    engine = wait_for_db(log)
    create_tables(engine, log)

    while True:
        try:
            feeds, ttl = feed_urls(log)
            estaciones = get_json(feeds["station_information"])["data"]["stations"]
            save_stations(engine, estaciones, log)
            log.info("arranque terminado: %d estaciones, ttl %s s", len(estaciones), ttl)
            break
        except Exception as error:
            log.error("no pude cargar el feed (%s), reintento en 30 s", error)
            time.sleep(30)

    # El bucle de rondas de station_status lo añade el issue #6.
    log.info("esperando %d segundos entre rondas", max(EVERY_SECONDS, ttl))


if __name__ == "__main__":
    main()
