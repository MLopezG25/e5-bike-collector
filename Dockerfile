# Imagen del colector. docker compose la construye sola.
FROM python:3.12-slim
WORKDIR /app
RUN pip install --no-cache-dir requests sqlalchemy psycopg2-binary
COPY collector.py schema.sql ./
CMD ["python", "-u", "collector.py"]
