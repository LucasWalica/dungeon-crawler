# Imagen del backend de Brotherhood of the Vault (Django + DRF).
# Base multi-arquitectura: funciona en x86 y ARM (Oracle Free Tier).
FROM python:3.12-slim

ENV PYTHONDONTWRITEBYTECODE=1 \
    PYTHONUNBUFFERED=1

WORKDIR /app

# Dependencia del sistema necesaria para psycopg.
RUN apt-get update \
    && apt-get install -y --no-install-recommends libpq5 \
    && rm -rf /var/lib/apt/lists/*

COPY requirements.txt .
RUN pip install --no-cache-dir -r requirements.txt

COPY . .

# Usuario no root por seguridad.
RUN useradd --create-home --shell /bin/bash appuser
USER appuser

EXPOSE 8000

# En producción el comando lo define docker-compose; este es el por defecto.
CMD ["sh", "-c", "python manage.py migrate --noinput && gunicorn config.wsgi:application --bind 0.0.0.0:8000"]