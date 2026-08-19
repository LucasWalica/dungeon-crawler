# Brotherhood of the Vault

Dungeon crawler de acción cooperativo (2-4 jugadores), top-down, combate en tiempo real.
Estética: dark fantasy gótico estilo Castlevania.

## Documentación

- [`PLAN.md`](PLAN.md) — plan de desarrollo, decisiones y fases.
- [`ART-PIPELINE.md`](ART-PIPELINE.md) — pipeline de creación artística (IA + LibreSprite + Godot).
- [`prompt-opencode-dungeon-crawler.md`](prompt-opencode-dungeon-crawler.md) — brief original.

## Estructura del repo

```
dungeon-crawler/
├── client/          # Juego (Godot 4.6 + GDScript)
├── server/          # Backend (Django + DRF + PostgreSQL, Docker)
└── docs/            # (plan y pipeline en la raíz por ahora)
```

## Requisitos

- Godot 4.6 (cliente) — instalar manualmente.
- Docker + Docker Compose (backend local).
- Python 3.12 + venv (desarrollo local del servidor, opcional si usas Docker).

## Quickstart

### Cliente (Godot)

```bash
# Abrir el proyecto del juego
godot --path client
# o desde el editor: Importar proyecto → client/project.godot
```

### Backend (Docker, recomendado para dev)

```bash
cd server
cp .env.example .env
docker compose up --build
# Healthcheck: curl http://localhost:8000/health/
```

### Backend (local con venv)

```bash
cd server
python3 -m venv .venv
.venv/bin/pip install -r requirements.txt
cp .env.example .env
# editar DATABASE_URL para apuntar a tu postgres local
.venv/bin/python manage.py migrate
.venv/bin/python manage.py runserver
```

### Deploy a Oracle Free Tier

Ver [`server/deploy/README-DEPLOY.md`](server/deploy/README-DEPLOY.md).