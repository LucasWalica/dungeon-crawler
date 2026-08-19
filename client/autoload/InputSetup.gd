extends Node
## Configura los actions del InputMap al arrancar.
##
## Se registran en código en vez de en project.godot para:
##   - No depender del formato serializado de input (menos fragil entre versiones).
##   - Permitir rebinding de teclas en el futuro sin tocar el proyecto.
##   - Que todo esté centralizado en un único sitio.

func _ready() -> void:
    _registrar_teclas("move_up", [KEY_W, KEY_UP])
    _registrar_teclas("move_down", [KEY_S, KEY_DOWN])
    _registrar_teclas("move_left", [KEY_A, KEY_LEFT])
    _registrar_teclas("move_right", [KEY_D, KEY_RIGHT])
    _registrar_teclas("dash", [KEY_SPACE, KEY_SHIFT])
    _registrar_teclas("attack1", [KEY_J, KEY_KP_0])
    _registrar_teclas("attack2", [KEY_K])
    _registrar_teclas("interact", [KEY_E])
    _registrar_teclas("inventory", [KEY_I])
    _registrar_teclas("status", [KEY_TAB])
    _registrar_teclas("pause", [KEY_ESCAPE])


## Registra una acción de movimiento con una lista de teclas físicas.
func _registrar_teclas(accion: StringName, teclas: Array[int]) -> void:
    if InputMap.has_action(accion):
        return
    InputMap.add_action(accion)
    for tecla: int in teclas:
        var evento := InputEventKey.new()
        evento.physical_keycode = tecla
        InputMap.action_add_event(accion, evento)