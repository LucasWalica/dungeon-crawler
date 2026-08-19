extends Area2D
## Proyectil del jugador (básico de rango y habilidades de proyectil).
## Viaja en línea recta, daña al primer enemigo que toca y puede perforar.

const VELOCIDAD: float = 560.0
const DISTANCIA_MAX: float = 640.0

var direccion: Vector2 = Vector2.RIGHT
var dano: int = 10
var perfora: bool = false
var elemento: String = ""
var _recorrido: float = 0.0
var _golpeados: Array = []


func _ready() -> void:
    rotation = direccion.angle()
    body_entered.connect(_on_body)


func _physics_process(delta: float) -> void:
    global_position += direccion * VELOCIDAD * delta
    _recorrido += VELOCIDAD * delta
    for body in get_overlapping_bodies():
        _on_body(body)
    if _recorrido >= DISTANCIA_MAX:
        queue_free()


func _on_body(body: Node2D) -> void:
    if body in _golpeados:
        return
    if not body.is_in_group("enemies") or not body.has_method("recibir_dano"):
        return
    _golpeados.append(body)
    body.recibir_dano(dano, global_position)
    CombatFX.numero_dano(str(dano), global_position, Color(1, 0.85, 0.4))
    _aplicar_elemento(body)
    if not perfora:
        queue_free()


func _aplicar_elemento(body: Node2D) -> void:
    if not body.has_method("_aplicar_buff"):
        return
    match elemento:
        "hielo":
            body._aplicar_buff("ralentizar", "Ralentizado", 2.0, Color(0.5, 0.8, 1.0))
        "fuego":
            body._aplicar_buff("quemado", "Quemado", 3.0, Color(1.0, 0.6, 0.2))
        _:
            pass