extends Node
## Efectos de combate globales: hit-stop, sacudida de cámara y números de daño.
## Autoload accesible desde cualquier nodo.

func hit_stop(duracion: float) -> void:
    """Congela brevemente el tiempo (impacto) y lo restaura."""
    if Engine.time_scale == 0.0:
        return
    Engine.time_scale = 0.0
    # ignore_time_scale=true: sin esto el timer no avanzaría con time_scale a 0.
    get_tree().create_timer(duracion, true, false, true).timeout.connect(func():
        Engine.time_scale = 1.0)


func shake(fuerza: float, duracion: float) -> void:
    """Sacude la cámara activa del grupo 'camera'."""
    var cam: Camera2D = _camera_actual()
    if cam and cam.has_method("shakear"):
        cam.shakear(fuerza, duracion)


func numero_dano(texto: String, posicion: Vector2, color: Color) -> void:
    """Crea un texto flotante (daño, curación, avisos) en el mundo."""
    var escena: PackedScene = load("res://scenes/effects/damage_number.tscn")
    var inst: Node = escena.instantiate()
    var escena_actual: Node = get_tree().current_scene
    if escena_actual:
        escena_actual.add_child(inst)
        inst.global_position = posicion
        inst.configurar(texto, color)


func _camera_actual() -> Camera2D:
    for nodo in get_tree().get_nodes_in_group("camera"):
        if nodo is Camera2D:
            return nodo
    return null