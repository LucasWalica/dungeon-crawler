extends EnemyBase
## Base de bosses por bioma (Fase 3).
##
## Patrones:
##   lich     - se mantiene a distancia y dispara ráfagas de proyectiles.
##              Habilidades: Furia del Lich (auto-buff de daño + nova) y
##              Nova de Sombra (ondas de choque a su alrededor).
##   treant   - golpe de área (ondas de choque) e invoca esbirros al 50%.
##              Habilidades: Regeneración (cura 2%/s) y Guardián (armadura).
##   forjador - embiste y suelta un aliento de fuego en abanico.
##              Habilidades: Armadura Fundida (armadura) y Lluvia de Lava.
##
## Fase 2: al bajar del 50% de vida acelera (más ataques y daño) y entra en
## ENRAGE permanente (+50% de daño, visible como estado).

const ArrowScene: PackedScene = preload("res://scenes/enemies/arrow.tscn")
const SlimeScene: PackedScene = preload("res://scenes/enemies/slime.tscn")
const ShockwaveScene: PackedScene = preload("res://scenes/effects/shockwave.tscn")

@export var patron: String = "lich"
@export var profundidad: int = 10

const VELOCIDAD_EMBESTIDA: float = 400.0
const DURACION_EMBESTIDA: float = 0.3
const TIEMPO_CARGA: float = 0.6
const RANGO_CONTACTO: float = 54.0
const MULT_ENRAGE: float = 1.5
const MULT_ARMADURA: float = 0.5

var _fase2: bool = false
var _invoco: bool = false
var _embestida_restante: float = 0.0
var _temporizador_habilidad: float = 4.0
var _t_regen_buff: float = 0.0
var _ultima_habilidad: String = ""
var _tinte_base: Color = Color.WHITE


func _ready() -> void:
    super()
    health.changed.connect(_on_hp_cambio)


func _physics_process(delta: float) -> void:
    super(delta)
    if _muerto:
        return
    _tick_regen(delta)
    _temporizador_habilidad -= delta
    if _temporizador_habilidad <= 0.0 and estado == "perseguir" and is_instance_valid(jugador):
        _temporizador_habilidad = _cd_habilidad()
        _lanzar_habilidad()


func _on_hp_cambio(actual: int, maximo: int) -> void:
    if _fase2 or maximo <= 0:
        return
    if actual <= maximo / 2:
        _fase2 = true
        cooldown_ataque = maxf(cooldown_ataque * 0.55, 0.7)
        velocidad *= 1.25
        _aplicar_buff("enrage", "ENRAGE", 9999.0, Color(1, 0.4, 0.2))
        _anunciar("FASE 2 — ENRAGE", Color(1, 0.4, 0.2))
        if patron == "treant":
            _invocar_esbirros()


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
            _tinte_base = Color(0.7, 0.85, 1.0)
        "treant":
            velocidad = 52.0
            dano = 24
            cooldown_ataque = 2.6
            rango_ataque = 90.0
            _tinte_base = Color(0.6, 0.85, 0.55)
        "forjador":
            velocidad = 100.0
            dano = 24
            cooldown_ataque = 1.5
            rango_ataque = 300.0
            _tinte_base = Color(1.0, 0.55, 0.3)
    sprite.modulate = _tinte_base


func _tinte_restaurar() -> Color:
    return _tinte_base


func _dano_actual() -> int:
    return int(round(dano * (MULT_ENRAGE if _tiene_buff("enrage") else 1.0)))


func _mult_recibido() -> float:
    if _tiene_buff("guardian") or _tiene_buff("fundida"):
        return MULT_ARMADURA
    return 1.0


func _cd_habilidad() -> float:
    match patron:
        "treant":
            return 8.0
        "forjador":
            return 7.0
        _:
            return 6.0


# --- Ataques normales ---------------------------------------------------------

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
                jugador.tomar_dano(_dano_actual(), global_position)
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
        flecha.dano = _dano_actual()
    AudioManager.play_sfx("attack_swing")
    CombatFX.shake(0.3, 0.15)


func _ataque_treant() -> void:
    AudioManager.play_sfx("attack_swing")
    CombatFX.shake(0.8, 0.4)
    _lanzar_ondas([70.0, 130.0, 190.0])


func _aliento_fuego() -> void:
    for i in range(3):
        var flecha: CharacterBody2D = ArrowScene.instantiate()
        _anadir_a_sala(flecha)
        flecha.global_position = global_position
        flecha.direccion = facing.rotated(deg_to_rad((i - 1) * 16.0))
        flecha.dano = _dano_actual()
    CombatFX.shake(0.4, 0.2)


func _invocar_esbirros() -> void:
    if _invoco:
        return
    _invoco = true
    var cantidad: int = 3 if patron == "treant" else 2
    for i in range(cantidad):
        var esbirro: CharacterBody2D = SlimeScene.instantiate()
        _anadir_a_sala(esbirro)
        esbirro.global_position = global_position + Vector2.from_angle(TAU * i / cantidad) * 60.0
        esbirro.jugador = jugador
        esbirro.escalar(profundidad)
        CombatFX.numero_dano("!ESBIRRO!", esbirro.global_position, Color(0.5, 0.9, 0.5))


# --- Habilidades --------------------------------------------------------------

func _lanzar_habilidad() -> void:
    var opciones: Array[String] = _habilidades_patron()
    if _ultima_habilidad != "":
        opciones.erase(_ultima_habilidad)
    if opciones.is_empty():
        opciones = _habilidades_patron()
    var hab: String = opciones[randi() % opciones.size()]
    _ultima_habilidad = hab
    match hab:
        "furia":
            _habilidad_furia()
        "nova":
            _habilidad_nova()
        "regen":
            _habilidad_regen()
        "guardian":
            _habilidad_guardian()
        "armadura":
            _habilidad_armadura()
        "lluvia":
            _habilidad_lluvia()


func _habilidades_patron() -> Array[String]:
    match patron:
        "treant":
            return ["regen", "guardian"]
        "forjador":
            return ["armadura", "lluvia"]
        _:
            return ["furia", "nova"]


func _habilidad_furia() -> void:
    _aplicar_buff("enrage", "ENRAGE", 6.0, Color(1, 0.4, 0.2))
    _anunciar("FURIA DEL LICH", Color(1, 0.5, 0.3))
    _lanzar_ondas([70.0, 130.0, 190.0])


func _habilidad_nova() -> void:
    _anunciar("NOVA DE SOMBRA", Color(0.7, 0.5, 1.0))
    AudioManager.play_sfx("attack_swing")
    CombatFX.shake(0.8, 0.4)
    _lanzar_ondas([90.0, 150.0, 210.0])


func _habilidad_regen() -> void:
    _aplicar_buff("regen", "REGEN", 6.0, Color(0.5, 1.0, 0.6))
    _anunciar("REGENERACIÓN", Color(0.5, 1.0, 0.6))


func _habilidad_guardian() -> void:
    _aplicar_buff("guardian", "GUARDIÁN", 6.0, Color(0.5, 0.95, 0.5))
    _anunciar("GUARDIÁN DE MADERA", Color(0.5, 0.95, 0.5))


func _habilidad_armadura() -> void:
    _aplicar_buff("fundida", "ARMADURA", 6.0, Color(1.0, 0.8, 0.3))
    _anunciar("ARMADURA FUNDIDA", Color(1.0, 0.8, 0.3))


func _habilidad_lluvia() -> void:
    _anunciar("LLUVIA DE LAVA", Color(1.0, 0.45, 0.2))
    AudioManager.play_sfx("attack_swing")
    CombatFX.shake(0.8, 0.4)
    for i in range(5):
        var angulo: float = TAU * i / 5.0
        var radio: float = randf_range(90.0, 260.0)
        var onda: Area2D = ShockwaveScene.instantiate()
        _anadir_a_sala(onda)
        onda.global_position = global_position + Vector2.from_angle(angulo) * radio
        onda.configurar(70.0, _dano_actual())


# --- Utilidades ---------------------------------------------------------------

func _tick_regen(delta: float) -> void:
    if not _tiene_buff("regen"):
        return
    _t_regen_buff += delta
    if _t_regen_buff >= 1.0:
        _t_regen_buff -= 1.0
        health.curar(maxi(2, health.maximo * 2 / 100))


func _lanzar_ondas(radios: Array) -> void:
    for radio in radios:
        var onda: Area2D = ShockwaveScene.instantiate()
        _anadir_a_sala(onda)
        onda.global_position = global_position
        onda.configurar(radio, _dano_actual())


func _anunciar(texto: String, color: Color) -> void:
    _mostrar_alerta()
    CombatFX.numero_dano(texto, global_position + Vector2(0, -64), color)


func _anadir_a_sala(nodo: Node) -> void:
    var escena_actual: Node = get_tree().current_scene
    if escena_actual:
        escena_actual.add_child(nodo)