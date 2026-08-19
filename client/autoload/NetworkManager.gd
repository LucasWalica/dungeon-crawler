extends Node
## Gestor de red (autoload).
##
## Fase 0: solo esqueleto. En la Fase 3 esto conectará con el backend Django
## (HTTP) para salas y persistencia, y con el servidor Godot autoritativo
## (ENet/UDP) para el combate.

signal conectado_a_backend
signal conectado_a_servidor(jugador_id: int)
signal desconectado

var backend_url: String = "http://127.0.0.1:8000"
var token: String = ""


func configurar_backend(url: String) -> void:
    """Configura la URL base del backend (Django)."""
    backend_url = url


func conectar_a_backend(usuario: String, clave: String) -> bool:
    """Placeholder: en Fase 3 hará POST /auth/token/ contra Django."""
    # TODO(Fase 3): petición HTTP real al backend.
    return false