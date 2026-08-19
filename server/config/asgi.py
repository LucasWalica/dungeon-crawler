"""
Configuración ASGI del proyecto.

Usa Channels para los websockets del lobby (parties y tablón de mazmorras)
y el ASGI de Django para el resto de peticiones HTTP (API REST).
"""

import os

from channels.routing import ProtocolTypeRouter, URLRouter
from django.core.asgi import get_asgi_application

os.environ.setdefault("DJANGO_SETTINGS_MODULE", "config.settings")

# Inicializamos Django ANTES de importar routing para que los modelos/registros
# de la app estén listos.
django_asgi = get_asgi_application()

import core.routing  # noqa: E402  (depende de Django inicializado)

application = ProtocolTypeRouter(
    {
        "http": django_asgi,
        "websocket": URLRouter(core.routing.websocket_urlpatterns),
    }
)