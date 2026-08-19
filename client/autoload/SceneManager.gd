extends Node
## Gestor de escenas (autoload).
##
## Fase 0: solo esqueleto. Centraliza los cambios de escena (menú → hub → run)
## y en Fase 3 controlará el flujo lobby → mazmorra con el servidor.

func cambiar_a(ruta: String) -> void:
    """Cambia a la escena indicada por ruta (res://...)."""
    get_tree().change_scene_to_file(ruta)