extends EnemyBase
## Arquero: enemigo a distancia con el mismo sistema de visión que el slime.
## Mantiene una banda de distancia y dispara flechas tras una carga visible
## (para que el jugador pueda esquivar).

const ArrowScene: PackedScene = preload("res://scenes/enemies/arrow.tscn")

const VELOCIDAD_ARQUERO: float = 90.0
const DISTANCIA_MIN: float = 200.0
const DISTANCIA_MAX: float = 320.0
const TIEMPO_CARGA: float = 0.6
const COOLDOWN_FLECHA: float = 1.8
const DANO_FLECHA: int = 8


func _preparar() -> void:
    velocidad = VELOCIDAD_ARQUERO
    dano = DANO_FLECHA
    cooldown_ataque = COOLDOWN_FLECHA
    rango_ataque = DISTANCIA_MAX
    radio_vision = 360.0
    medio_fov = 60.0
    mantener_distancia = true
    distancia_ideal = 260.0
    xp_valor = 12
    prob_drop_item = 0.08


func _puede_atacar(dist: float) -> bool:
    return dist >= DISTANCIA_MIN and dist <= DISTANCIA_MAX


func _iniciar_ataque() -> void:
    estado = "atacar"
    _carga_restante = TIEMPO_CARGA
    _mostrar_alerta()


func _ejecutar_ataque() -> void:
    var arrow := ArrowScene.instantiate()
    arrow.direccion = facing
    arrow.dano = DANO_FLECHA
    get_tree().current_scene.add_child(arrow)
    arrow.global_position = global_position + facing * 28