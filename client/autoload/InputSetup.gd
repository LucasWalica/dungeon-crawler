extends Node
## Configura los actions del InputMap al arrancar y permite rebindearlos.
##
## Los actions se registran en código (no en project.godot) para centralizar
## la configuración y permitir rebinding con persistencia en user://controles.cfg.
## Convención de códigos en los defaults: enteros positivos = keycode físico,
## enteros negativos = botón de ratón (1=izq, 2=der, 3=centro).

const DEFAULTS := {
    "move_up": [KEY_W, KEY_UP],
    "move_down": [KEY_S, KEY_DOWN],
    "move_left": [KEY_A, KEY_LEFT],
    "move_right": [KEY_D, KEY_RIGHT],
    "dash": [KEY_SPACE, KEY_SHIFT],
    "basic_attack": [KEY_J, KEY_KP_0, -1],
    "move_to": [-2],
    "interact": [KEY_E],
    "inventory": [KEY_I],
    "status": [KEY_TAB],
    "ui_cancel": [KEY_ESCAPE],
    "pause": [KEY_ESCAPE],
    "skill_1": [KEY_1],
    "skill_2": [KEY_2],
    "skill_3": [KEY_3],
    "skill_4": [KEY_4],
    "skill_5": [KEY_5],
    "skill_6": [KEY_6],
    "skill_7": [KEY_7],
    "skill_8": [KEY_8],
    "skill_9": [KEY_9],
}

## Acciones mostradas en la UI de controles con su etiqueta legible.
const ACCIONES_UI := [
    {"accion": "move_up", "label": "Mover arriba"},
    {"accion": "move_down", "label": "Mover abajo"},
    {"accion": "move_left", "label": "Mover izquierda"},
    {"accion": "move_right", "label": "Mover derecha"},
    {"accion": "dash", "label": "Dash / esquivar"},
    {"accion": "basic_attack", "label": "Ataque básico"},
    {"accion": "move_to", "label": "Mover a (clic) / apuntar"},
    {"accion": "interact", "label": "Interactuar (cofres, tablón)"},
    {"accion": "inventory", "label": "Inventario"},
    {"accion": "status", "label": "Panel de personaje"},
    {"accion": "ui_cancel", "label": "Cerrar / pausa"},
    {"accion": "skill_1", "label": "Habilidad 1"},
    {"accion": "skill_2", "label": "Habilidad 2"},
    {"accion": "skill_3", "label": "Habilidad 3"},
    {"accion": "skill_4", "label": "Habilidad 4"},
    {"accion": "skill_5", "label": "Habilidad 5"},
    {"accion": "skill_6", "label": "Habilidad 6"},
    {"accion": "skill_7", "label": "Habilidad 7"},
    {"accion": "skill_8", "label": "Habilidad 8"},
    {"accion": "skill_9", "label": "Habilidad 9"},
]

const RUTA_CFG: String = "user://controles.cfg"


func _ready() -> void:
    _registrar_defaults()
    _cargar_personalizaciones()


func _registrar_defaults() -> void:
    for accion in DEFAULTS:
        if InputMap.has_action(accion):
            continue
        InputMap.add_action(accion)
        for codigo: int in DEFAULTS[accion]:
            InputMap.action_add_event(accion, _evento(codigo))


func _evento(codigo: int) -> InputEvent:
    if codigo < 0:
        var ev := InputEventMouseButton.new()
        ev.button_index = -codigo
        ev.pressed = true
        return ev
    var ev := InputEventKey.new()
    ev.physical_keycode = codigo
    return ev


## Sustituye el binding de una acción por una única tecla/botón.
func reasignar(accion: String, codigo: int) -> void:
    if not InputMap.has_action(accion):
        return
    InputMap.action_erase_events(accion)
    InputMap.action_add_event(accion, _evento(codigo))
    guardar()


func restablecer() -> void:
    for accion in DEFAULTS:
        InputMap.action_erase_events(accion)
        for codigo: int in DEFAULTS[accion]:
            InputMap.action_add_event(accion, _evento(codigo))
    guardar()


func guardar() -> void:
    var cfg := ConfigFile.new()
    for accion in DEFAULTS:
        var codigos: Array[int] = []
        for e in InputMap.action_get_events(accion):
            if e is InputEventKey:
                codigos.append(e.physical_keycode)
            elif e is InputEventMouseButton:
                codigos.append(-e.button_index)
        cfg.set_value("controles", accion, codigos)
    cfg.save(RUTA_CFG)


func _cargar_personalizaciones() -> void:
    var cfg := ConfigFile.new()
    if cfg.load(RUTA_CFG) != OK:
        return
    for accion in DEFAULTS:
        var codigos: Array = cfg.get_value("controles", accion, [])
        if codigos.is_empty():
            continue
        InputMap.action_erase_events(accion)
        for c in codigos:
            InputMap.action_add_event(accion, _evento(int(c)))


## Texto legible del binding actual de una acción (para la UI).
func texto_accion(accion: String) -> String:
    var partes: Array[String] = []
    for e in InputMap.action_get_events(accion):
        if e is InputEventKey:
            partes.append(OS.get_keycode_string(e.physical_keycode))
        elif e is InputEventMouseButton:
            match e.button_index:
                MOUSE_BUTTON_LEFT:
                    partes.append("Clic izq.")
                MOUSE_BUTTON_RIGHT:
                    partes.append("Clic der.")
                _:
                    partes.append("Botón %d" % e.button_index)
    return ", ".join(partes) if not partes.is_empty() else "—"