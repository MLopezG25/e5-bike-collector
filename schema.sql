-- Tablas del proyecto. Se puede ejecutar más de una vez sin problema.

CREATE TABLE IF NOT EXISTS stations (
    station_id TEXT PRIMARY KEY,
    name TEXT NOT NULL,
    lat DOUBLE PRECISION NOT NULL,
    lon DOUBLE PRECISION NOT NULL,
    capacity INTEGER NOT NULL
);

-- Una fila por estación y momento. La clave evita guardar dos veces la misma foto.
CREATE TABLE IF NOT EXISTS station_status (
    station_id TEXT NOT NULL REFERENCES stations(station_id),
    last_reported TIMESTAMPTZ NOT NULL,
    num_bikes_available INTEGER NOT NULL,
    num_docks_available INTEGER NOT NULL,
    is_renting BOOLEAN NOT NULL,
    is_returning BOOLEAN NOT NULL,
    PRIMARY KEY (station_id, last_reported)
);
