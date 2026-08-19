extends Area2D
## Onda de choque (boss treant): crece desde el centro y daña al jugador
## cuando le alcanza. Se destruye al llegar a su radio máximo.

var _radio_max: float = 190.0
var _radio: float = 12.0
var _velocidad: float = 300.0
var _dano: int = 24
var _hizo_dano: bool = false
var _radio_visual: float = 24.0


func configurar(radio_max: float, dano: int) -> void:
    _radio_max = radio_max
    _dano = dano


func _ready() -> void:
    body_entered.connect(_on_body)
    var pts := PackedVector2Array()
    var seg: int = 24
    for i in range(seg):
        var angulo: float = TAU * i / seg
        pts.append(Vector2(cos(angulo), sin(angulo)) * _radio_visual)
    $Ring.polygon = pts
    $Shape.shape.radius = _radio
    var tw: Tween = create_tween()
    tw.tween_property($Ring, "modulate:a", 0.0, 0.7)


func _physics_process(delta: float) -> void:
    _radio += _velocidad * delta
    $Shape.shape.radius = _radio
    $Ring.scale = Vector2.ONE * (_radio / _radio_visual)
    if _radio >= _radio_max:
        queue_free()


func _on_body(body: Node2D) -> void:
    if _hizo_dano:
        return
    if body.is_in_group("player") and body.has_method("tomar_dano"):
        body.tomar_dano(_dano, global_position)
        CombatFX.numero_dano(str(_dano), global_position, Color(1, 0.7, 0.3))
        _hizo_dano = true