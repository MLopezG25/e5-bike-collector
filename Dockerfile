# Image for the collector. docker compose builds it automatically.
FROM python:3.12-slim
WORKDIR /app
RUN pip install --no-cache-dir requests sqlalchemy psycopg2-binary
COPY collector.py .
CMD ["python", "-u", "collector.py"]
