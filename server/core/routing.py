"""Rutas websocket de la app core."""

from django.urls import path

from core.consumers import LobbyConsumer

websocket_urlpatterns = [
    path("ws/lobby/", LobbyConsumer.as_asgi()),
]