extends EnemyBase
## Bruto: enemigo tanque. Lento y pesado; embiste al jugador tras una carga
## visible (la alerta avisa del ataque) con daño y knockback fuertes.

const VELOCIDAD_BRUTO: float = 70.0
const VELOCIDAD_EMBESTIDA: float = 380.0
const TIEMPO_CARGA: float = 0.7
const COOLDOWN_EMBESTIDA: float = 2.2
const DANO_EMBESTIDA: int = 20
const RANGO_GOLPE: float = 46.0
const DURACION_EMBESTIDA: float = 0.25

var _lunge_restante: float = 0.0


func _preparar() -> void:
    velocidad = VELOCIDAD_BRUTO
    dano = DANO_EMBESTIDA
    cooldown_ataque = COOLDOWN_EMBESTIDA
    rango_ataque = 60.0
    radio_vision = 260.0
    medio_fov = 45.0
    radio_deteccion_cercana = 40.0
    xp_valor = 20
    prob_drop_item = 0.15


func _iniciar_ataque() -> void:
    estado = "atacar"
    _carga_restante = TIEMPO_CARGA
    _mostrar_alerta()


func _procesar_atacar(delta: float, ve_jugador: bool) -> void:
    if not ve_jugador or not is_instance_valid(jugador):
        estado = "perseguir"
        return
    facing = (jugador.global_position - global_position).normalized()

    if _lunge_restante > 0.0:
        _lunge_restante -= delta
        velocity = facing * VELOCIDAD_EMBESTIDA
        move_and_slide()
        if global_position.distance_to(jugador.global_position) <= RANGO_GOLPE:
            if jugador.has_method("tomar_dano"):
                jugador.tomar_dano(dano, global_position)
            CombatFX.shake(0.6, 0.3)
        if _lunge_restante <= 0.0:
            _cooldown_ataque = cooldown_ataque
            estado = "perseguir"
        return

    velocity = Vector2.ZERO
    move_and_slide()
    _carga_restante -= delta
    if _carga_restante <= 0.0:
        _lunge_restante = DURACION_EMBESTIDA