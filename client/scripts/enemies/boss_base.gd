extends EnemyBase
## Base de bosses por bioma (Fase 3).
##
## Patrones:
##   lich     - se mantiene a distancia y dispara ráfagas de proyectiles.
##   treant   - golpe de área (ondas de choque) e invoca esbirros al 50%.
##   forjador - embiste y al acabar suelta un aliento de fuego en abanico.
##
## Fase 2: al bajar del 50% de vida acelera (más ataques y daño).

const ArrowScene: PackedScene = preload("res://scenes/enemies/arrow.tscn")
const SlimeScene: PackedScene = preload("res://scenes/enemies/slime.tscn")
const ShockwaveScene: PackedScene = preload("res://scenes/effects/shockwave.tscn")

@export var patron: String = "lich"
@export var profundidad: int = 10

var _fase2: bool = false
var _invoco: bool = false
var _embestida_restante: float = 0.0

const VELOCIDAD_EMBESTIDA: float = 400.0
const DURACION_EMBESTIDA: float = 0.3
const TIEMPO_CARGA: float = 0.6
const RANGO_CONTACTO: float = 54.0


func _ready() -> void:
    super()
    health.changed.connect(_on_hp_cambio)


func _on_hp_cambio(actual: int, maximo: int) -> void:
    if _fase2 or maximo <= 0:
        return
    if actual <= maximo / 2:
        _fase2 = true
        cooldown_ataque = maxf(cooldown_ataque * 0.55, 0.7)
        velocidad *= 1.25
        _mostrar_alerta()
        if patron == "treant":
            _invocar_esbirros()
        CombatFX.numero_dano("FASE 2", global_position + Vector2(0, -40), Color(1, 0.5, 0.2))


func _preparar() -> void:
    radio_vision = 480.0
    radio_deteccion_cercana = 90.0
    mantener_distancia = patron == "lich"
    distancia_ideal = 300.0
    match patron:
        "lich":
            velocidad = 90.0
            dano = 14
            cooldown_ataque = 1.7
            rango_ataque = 420.0
            sprite.modulate = Color(0.7, 0.85, 1.0)
        "treant":
            velocidad = 52.0
            dano = 24
            cooldown_ataque = 2.6
            rango_ataque = 90.0
            sprite.modulate = Color(0.6, 0.85, 0.55)
        "forjador":
            velocidad = 100.0
            dano = 24
            cooldown_ataque = 1.5
            rango_ataque = 300.0
            sprite.modulate = Color(1.0, 0.55, 0.3)


func _puede_atacar(dist: float) -> bool:
    if patron == "lich":
        return dist <= rango_ataque and dist >= 130.0
    return dist <= rango_ataque


func _iniciar_ataque() -> void:
    if patron == "forjador":
        estado = "atacar"
        _carga_restante = TIEMPO_CARGA
        _mostrar_alerta()
        return
    super()


func _procesar_atacar(delta: float, ve_jugador: bool) -> void:
    if patron == "forjador":
        _procesar_forjador(delta, ve_jugador)
        return
    super(delta, ve_jugador)


func _procesar_forjador(delta: float, ve_jugador: bool) -> void:
    if not ve_jugador or not is_instance_valid(jugador):
        estado = "perseguir"
        return
    facing = (jugador.global_position - global_position).normalized()

    if _embestida_restante > 0.0:
        _embestida_restante -= delta
        velocity = facing * VELOCIDAD_EMBESTIDA
        move_and_slide()
        if global_position.distance_to(jugador.global_position) <= RANGO_CONTACTO:
            if jugador.has_method("tomar_dano"):
                jugador.tomar_dano(dano, global_position)
            CombatFX.shake(0.6, 0.3)
        if _embestida_restante <= 0.0:
            _aliento_fuego()
            _cooldown_ataque = cooldown_ataque
            estado = "perseguir"
        return

    velocity = Vector2.ZERO
    move_and_slide()
    _carga_restante -= delta
    if _carga_restante <= 0.0:
        _embestida_restante = DURACION_EMBESTIDA


func _ejecutar_ataque() -> void:
    match patron:
        "lich":
            _ataque_lich()
        "treant":
            _ataque_treant()


func _ataque_lich() -> void:
    var n: int = 5 if _fase2 else 3
    for i in range(n):
        var flecha: CharacterBody2D = ArrowScene.instantiate()
        _anadir_a_sala(flecha)
        flecha.global_position = global_position
        flecha.direccion = facing.rotated(deg_to_rad((i - (n - 1) / 2.0) * 12.0))
        flecha.dano = dano
    AudioManager.play_sfx("attack_swing")
    CombatFX.shake(0.3, 0.15)


func _ataque_treant() -> void:
    AudioManager.play_sfx("attack_swing")
    CombatFX.shake(0.8, 0.4)
    for radio in [70.0, 130.0, 190.0]:
        var onda: Area2D = ShockwaveScene.instantiate()
        _anadir_a_sala(onda)
        onda.global_position = global_position
        onda.configurar(radio, dano)


func _aliento_fuego() -> void:
    for i in range(3):
        var flecha: CharacterBody2D = ArrowScene.instantiate()
        _anadir_a_sala(flecha)
        flecha.global_position = global_position
        flecha.direccion = facing.rotated(deg_to_rad((i - 1) * 16.0))
        flecha.dano = dano
    CombatFX.shake(0.4, 0.2)


func _invocar_esbirros() -> void:
    if _invoco:
        return
    _invoco = true
    for i in range(3):
        var esbirro: CharacterBody2D = SlimeScene.instantiate()
        _anadir_a_sala(esbirro)
        esbirro.global_position = global_position + Vector2.from_angle(TAU * i / 3.0) * 60.0
        esbirro.jugador = jugador
        esbirro.escalar(profundidad)
        CombatFX.numero_dano("!ESBIRRO!", esbirro.global_position, Color(0.5, 0.9, 0.5))


func _anadir_a_sala(nodo: Node) -> void:
    var escena_actual: Node = get_tree().current_scene
    if escena_actual:
        escena_actual.add_child(nodo)