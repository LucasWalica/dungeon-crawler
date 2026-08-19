extends Camera2D
## Cámara que sigue al jugador con sacudida al recibir/realizar daño.
## Se registra en el grupo 'camera' para que CombatFX pueda sacudirla.

var _shake_restante: float = 0.0
var _shake_fuerza: float = 0.0


func _ready() -> void:
    add_to_group("camera")
    position_smoothing_enabled = true
    position_smoothing_speed = 6.0


func _process(delta: float) -> void:
    if _shake_restante > 0.0:
        _shake_restante -= delta
        offset = Vector2(
            randf_range(-_shake_fuerza, _shake_fuerza),
            randf_range(-_shake_fuerza, _shake_fuerza),
        )
    else:
        offset = Vector2.ZERO


func shakear(fuerza: float, duracion: float) -> void:
    _shake_fuerza = fuerza
    _shake_restante = duracion