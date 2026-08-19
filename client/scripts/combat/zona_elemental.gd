extends Area2D
## Zona elemental persistente del druida: daña y ralentiza a los enemigos
## dentro durante su duración.

const DURACION: float = 5.0
const TICK: float = 0.5
const RADIO: float = 130.0

var dano: int = 12
var elemento: String = "fuego"

var _t_tick: float = 0.0
var _vida: float = DURACION


func _ready() -> void:
    body_entered.connect(_on_body)
    get_tree().create_timer(DURACION).timeout.connect(queue_free)


func _physics_process(delta: float) -> void:
    _vida -= delta
    _t_tick -= delta
    if _t_tick <= 0.0:
        _t_tick = TICK
        _golpear()
    if _vida <= 0.0:
        queue_free()


func _golpear() -> void:
    for body in get_overlapping_bodies():
        _on_body(body)


func _on_body(body: Node2D) -> void:
    if not body.is_in_group("enemies") or not body.has_method("recibir_dano"):
        return
    body.recibir_dano(dano, global_position)
    CombatFX.numero_dano(str(dano), global_position + Vector2(0, -20), Color(0.7, 0.9, 1.0))
    if body.has_method("_aplicar_buff"):
        body._aplicar_buff("ralentizar", "Ralentizado", 1.0, Color(0.5, 0.8, 1.0))