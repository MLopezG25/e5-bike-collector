"""Local GBFS feed with simulated bike stations, for testing when the real feed is not available.

Usage:  python mock_gbfs.py          ->  http://localhost:8001/gbfs.json
The data change every minute, like a real feed. The numbers are fictional.
From the collector container, use GBFS_URL=http://host.docker.internal:8001/gbfs.json
"""
import json
import math
import random
import time
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer

PORT = 8001
BASE = f"http://localhost:{PORT}"
NAMES = ["Obelisco", "Riazor", "Orzán", "Os Cantóns", "Praza de Pontevedra", "Agra do Orzán",
         "Os Mallos", "Cuatro Camiños", "Matogrande", "Elviña", "Monte Alto", "Santa Margarida",
         "Ciudad Vieja", "Paseo das Pontes", "A Falperra", "Zalaeta", "Castrillón", "Labañou",
         "San Diego", "Eirís", "Mesoiro", "Oza", "Durán Loriga", "Abente y Lago", "Palexco"]
STATIONS = [{"station_id": str(i + 1), "name": n, "lat": round(43.36 + 0.004 * math.sin(i), 5),
             "lon": round(-8.41 + 0.004 * math.cos(i), 5), "capacity": 15 + (i * 7) % 16}
            for i, n in enumerate(NAMES)]


def wrap(data):
    return {"last_updated": int(time.time()), "ttl": 60, "version": "2.3", "data": data}


def status():
    now = int(time.time())
    rng = random.Random(now // 60)
    out = []
    for i, s in enumerate(STATIONS):
        bikes = max(0, min(s["capacity"], round(s["capacity"] * (0.5 + 0.45 * math.sin(now / 3600 + i)) + rng.randint(-2, 2))))
        out.append({"station_id": s["station_id"], "num_bikes_available": bikes,
                    "num_docks_available": s["capacity"] - bikes, "is_installed": 1,
                    "is_renting": 1, "is_returning": 1, "last_reported": now - rng.randint(0, 90)})
    return {"stations": out}


FEEDS = {
    # The feed URLs use the same host the client used (localhost or host.docker.internal)
    "/gbfs.json": lambda base: wrap({"en": {"feeds": [
        {"name": "station_information", "url": f"{base}/station_information.json"},
        {"name": "station_status", "url": f"{base}/station_status.json"}]}}),
    "/station_information.json": lambda base: wrap({"stations": STATIONS}),
    "/station_status.json": lambda base: wrap(status()),
}


class Handler(BaseHTTPRequestHandler):
    def do_GET(self):
        if self.path not in FEEDS:
            self.send_error(404)
            return
        base = "http://" + self.headers.get("Host", f"localhost:{PORT}")
        body = json.dumps(FEEDS[self.path](base), ensure_ascii=False).encode()
        self.send_response(200)
        self.send_header("Content-Type", "application/json; charset=utf-8")
        self.end_headers()
        self.wfile.write(body)

    def log_message(self, *args):
        pass


if __name__ == "__main__":
    print(f"Mock GBFS feed at {BASE}/gbfs.json")
    ThreadingHTTPServer(("0.0.0.0", PORT), Handler).serve_forever()
