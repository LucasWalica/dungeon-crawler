# Deploy del backend a Oracle Free Tier (o cualquier VPS con Docker).

## Requisitos previos en el VPS (una sola vez)

1. Instalar Docker en la instancia (Ubuntu ARM):

   ```bash
   curl -fsSL https://get.docker.com | sh
   sudo usermod -aG docker $USER
   # cerrar sesión y volver a entrar
   ```

2. Abrir puertos en Oracle Cloud:
   - Panel de Oracle → Networking → Security Lists → ingress rules:
     - `8000/tcp` (API backend)
     - `7777/udp` (futuro servidor de juego Godot, Fase 3)

3. Comprobar acceso SSH desde tu máquina:

   ```bash
   ssh -i ~/.ssh/oracle.pem ubuntu@<IP_DE_LA_INSTANCIA>
   ```

## Despliegue

Desde tu máquina local, en `server/`:

```bash
# Preparar el .env de producción localmente (si aún no existe)
cp .env.example .env
# editar .env: DJANGO_DEBUG=False, SECRET_KEY fuerte, ALLOWED_HOSTS con tu IP

# Ejecutar el despliegue (usuario por defecto: ubuntu)
./deploy/deploy.sh ubuntu@<IP_DE_LA_INSTANCIA>

# o indicando otra clave SSH
./deploy/deploy.sh ubuntu@<IP_DE_LA_INSTANCIA> /ruta/a/otra.pem
```

El script:
1. Sincroniza `server/` al VPS en `/opt/botv` (con rsync, excluyendo `.venv`, `.env` y caches).
2. Sube tu `.env` local (o genera uno desde `.env.example` si no existe).
3. Hace build de la imagen y arranca `docker compose up -d` en el VPS.
4. Comprueba el healthcheck en `http://<IP>:8000/health/`.

## Comprobación

```bash
curl http://<IP>:8000/health/
# {"status": "ok", "database": true}
```

## Notas

- La imagen usa `python:3.12-slim` (multi-arquitectura) → funciona en ARM (Oracle Ampere).
- El servidor aplica migraciones automáticamente al arrancar.
- Para actualizar después de un cambio: ejecuta el script de nuevo (solo cambia lo necesario).
- Los datos (Postgres) viven en un volumen Docker del VPS y NO se borran al redesplegar.