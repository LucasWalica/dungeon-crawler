"""
Configuración de rutas del proyecto.

Incluye el admin de Django y las rutas de la app `core`.
"""
from django.contrib import admin
from django.urls import include, path

urlpatterns = [
    path("admin/", admin.site.urls),
    path("", include("core.urls")),
]