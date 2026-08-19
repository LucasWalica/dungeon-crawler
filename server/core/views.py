"""Vistas de la app core.

Fase 0: solo el healthcheck. En fases siguientes vivirán aquí los endpoints
de auth, personajes, salas y resultados de run.
"""
from django.db import connection
from django.http import JsonResponse


def health(request):
    """Healthcheck: estado del servicio y conexión a la base de datos."""
    db_ok = True
    try:
        with connection.cursor() as cursor:
            cursor.execute("SELECT 1")
    except Exception:
        db_ok = False
    return JsonResponse({"status": "ok" if db_ok else "degraded", "database": db_ok})