extends CharacterBody2D
## Control del personaje del jugador (prototipo Fase 1).
## Movimiento 8 direcciones, dash con i-frames, combo de ataque de 3 golpes
## (el tercero pega más fuerte), knockback y estados de dolor/muerte.

signal hp_cambio(actual: int, maximo: int)
signal murio
signal dash_cambio(disponible: bool)
signal combo_cambio(conteo: int)

const VELOCIDAD: float = 240.0
const VELOCIDAD_DASH: float = 760.0
const DURACION_DASH: float = 0.18
const COOLDOWN_DASH: float = 1.1
const DURACION_DOLOR: float = 0.25
const I_FRAMES_TRAS_DANO: float = 0.6
const VENTANA_COMBO: float = 0.25
const DANOS_GOLPE: Array[int] = [12, 12, 18]
const VELOCIDADES_GOLPE: Array[float] = [140.0, 180.0, 240.0]
const DURACIONES_GOLPE: Array[float] = [0.22, 0.24, 0.3]
const DANO_GIRO: int = 25
const DURACION_GIRO: float = 0.35
const COOLDOWN_GIRO: float = 3.0
const TIEMPO_COMBO: float = 2.5

@onready var sprite: Sprite2D = $Sprite
@onready var hitbox_ataque: Area2D = $AttackHitbox
@onready var spin_hitbox: Area2D = $SpinHitbox
@onready var health: Health = $Health

var facing: Vector2 = Vector2.DOWN
var estado: String = "idle"
var dash_disponible: bool = true
var _knockback: Vector2 = Vector2.ZERO
var _golpeados: Array = []
var _golpeados_giro: Array = []
var _paso_combo: int = 0
var _ataque_timer: float = 0.0
var _ventana_combo: float = 0.0
var _cooldown_giro: float = 0.0
var _giro_timer: float = 0.0
var _conteo_combo: int = 0
var _combo_timer: float = 0.0


func _ready() -> void:
    add_to_group("player")
    health.changed.connect(func(a: int, m: int): hp_cambio.emit(a, m))
    health.murio.connect(_on_murio)
    hitbox_ataque.body_entered.connect(_on_attack_hit)
    spin_hitbox.body_entered.connect(_on_spin_hit)
    GameManager.perk_cambio.connect(_recalcular_mods)
    GameManager.equip_cambio.connect(_recalcular_mods)
    GameManager.clase_cambio.connect(_aplicar_clase)
    _aplicar_clase()
    _recalcular_mods()


func _clase() -> Dictionary:
    return GameManager.CLASES.get(GameManager.clase, GameManager.CLASES["guerrero"])


func _aplicar_clase() -> void:
    """Tinte visual según la clase y recálculo de stats."""
    modulate = _clase().color
    _recalcular_mods()


func _cuenta_perk(id: String) -> int:
    return GameManager.perk_cuenta(id)


func _stats_item(id: String) -> float:
    return float(GameManager.stats_equipadas().get(id, 0))


func _aplicar_crit(base: int) -> int:
    """Aplica la probabilidad de crítico (clase + equipo): daño x2."""
    var crit: float = _stats_item("crit") + float(_clase().get("crit", 0))
    if randf() * 100.0 < crit:
        return base * 2
    return base


func _recalcular_mods() -> void:
    """Reaplica vida máxima según clase, perks y equipo tras cambiar algo."""
    var nuevo_maximo: int = maxi(100 + int(_clase().get("vida", 0)) + 25 * _cuenta_perk("vida") + int(_stats_item("vida")), 1)
    var delta: int = nuevo_maximo - health.maximo
    health.maximo = nuevo_maximo
    if delta > 0:
        health.actual = mini(health.actual + delta, health.maximo)
        hp_cambio.emit(health.actual, health.maximo)


func _physics_process(delta: float) -> void:
    if _conteo_combo > 0:
        _combo_timer -= delta
        if _combo_timer <= 0.0:
            _conteo_combo = 0
            combo_cambio.emit(0)
    if _cooldown_giro > 0.0:
        _cooldown_giro -= delta

    match estado:
        "idle":
            _procesar_idle(delta)
        "dash":
            _procesar_dash(delta)
        "ataque":
            _procesar_ataque(delta)
        "giro":
            _procesar_giro(delta)
        "dolor":
            _procesar_dolor(delta)
        "muerto":
            velocity = Vector2.ZERO
            move_and_slide()


func _procesar_idle(delta: float) -> void:
    if _ventana_combo > 0.0:
        _ventana_combo -= delta
        if _ventana_combo <= 0.0:
            _paso_combo = 0

    var dir: Vector2 = Input.get_vector("move_left", "move_right", "move_up", "move_down")
    if dir != Vector2.ZERO:
        facing = dir
    velocity = dir * VELOCIDAD * (1.0 + 0.12 * _cuenta_perk("velocidad") + _clase().get("velocidad", 0) / 100.0 + _stats_item("velocidad") / 100.0)
    move_and_slide()

    if Input.is_action_just_pressed("dash") and dash_disponible:
        _empezar_dash()
    elif Input.is_action_just_pressed("attack1"):
        if _ventana_combo > 0.0 and _paso_combo < 2:
            _paso_combo += 1
        else:
            _paso_combo = 0
        _empezar_ataque()
    elif Input.is_action_just_pressed("attack2") and _cooldown_giro <= 0.0:
        _empezar_giro()


func _empezar_dash() -> void:
    estado = "dash"
    dash_disponible = false
    dash_cambio.emit(false)
    AudioManager.play_sfx("dash")
    health.establecer_invulnerable(true)
    get_tree().create_timer(COOLDOWN_DASH * pow(0.8, _cuenta_perk("dash_cd")) * (1.0 - _stats_item("dash_cd") / 100.0)).timeout.connect(func():
        dash_disponible = true
        dash_cambio.emit(true))
    get_tree().create_timer(DURACION_DASH).timeout.connect(_terminar_dash)


func _terminar_dash() -> void:
    if estado == "dash":
        estado = "idle"
    # Pequeña gracia tras el dash antes de volver a ser vulnerable.
    get_tree().create_timer(0.12).timeout.connect(func():
        if is_instance_valid(self):
            health.establecer_invulnerable(false))


func _procesar_dash(delta: float) -> void:
    velocity = facing * VELOCIDAD_DASH
    move_and_slide()


func _empezar_ataque() -> void:
    if estado != "idle":
        return
    estado = "ataque"
    _golpeados.clear()
    hitbox_ataque.monitoring = true
    hitbox_ataque.position = facing * 26
    hitbox_ataque.scale = Vector2(1.5, 1.5) if _paso_combo == 2 else Vector2.ONE
    _ataque_timer = DURACIONES_GOLPE[_paso_combo]
    velocity = facing * VELOCIDADES_GOLPE[_paso_combo]
    _ventana_combo = 0.0
    AudioManager.play_sfx("attack_swing")
    CombatFX.hit_stop(0.05 if _paso_combo < 2 else 0.08)
    var tw: Tween = create_tween()
    tw.tween_property(sprite, "scale", Vector2(1.2, 0.8), 0.06)
    tw.tween_property(sprite, "scale", Vector2.ONE, 0.12)


func _procesar_ataque(delta: float) -> void:
    _ataque_timer -= delta
    move_and_slide()
    if _ataque_timer <= 0.0:
        hitbox_ataque.monitoring = false
        hitbox_ataque.position = Vector2.ZERO
        hitbox_ataque.scale = Vector2.ONE
        # Tras el tercer golpe el combo se cierra.
        _ventana_combo = VENTANA_COMBO if _paso_combo < 2 else 0.0
        if _paso_combo == 2:
            _paso_combo = 0
        estado = "idle"


func _on_attack_hit(body: Node2D) -> void:
    if body in _golpeados:
        return
    _golpeados.append(body)
    if body.has_method("recibir_dano"):
        var d: int = _aplicar_crit(int(round(DANOS_GOLPE[_paso_combo] * (1.0 + 0.15 * _cuenta_perk("dano") + _clase().get("dano", 0) / 100.0) + _stats_item("dano"))))
        body.recibir_dano(d, global_position)
        AudioManager.play_sfx("hit_enemy")
        _conteo_combo += 1
        _combo_timer = TIEMPO_COMBO
        combo_cambio.emit(_conteo_combo)


func _empezar_giro() -> void:
    if estado != "idle":
        return
    estado = "giro"
    _golpeados_giro.clear()
    spin_hitbox.monitoring = true
    _giro_timer = DURACION_GIRO
    _cooldown_giro = COOLDOWN_GIRO * pow(0.75, _cuenta_perk("giro_cd")) * (1.0 - _stats_item("giro_cd") / 100.0)
    velocity = Vector2.ZERO
    AudioManager.play_sfx("attack_swing")
    CombatFX.shake(0.3, 0.15)
    var tw: Tween = create_tween()
    tw.tween_property(sprite, "rotation", rotation + TAU, DURACION_GIRO)


func _procesar_giro(delta: float) -> void:
    _giro_timer -= delta
    move_and_slide()
    if _giro_timer <= 0.0:
        spin_hitbox.monitoring = false
        sprite.rotation = 0.0
        estado = "idle"


func _on_spin_hit(body: Node2D) -> void:
    if body in _golpeados_giro:
        return
    _golpeados_giro.append(body)
    if body.has_method("recibir_dano"):
        var d: int = _aplicar_crit(int(round(DANO_GIRO * (1.0 + 0.15 * _cuenta_perk("dano") + _clase().get("dano", 0) / 100.0) + _stats_item("dano"))))
        body.recibir_dano(d, global_position)
        AudioManager.play_sfx("hit_enemy")
        _conteo_combo += 1
        _combo_timer = TIEMPO_COMBO
        combo_cambio.emit(_conteo_combo)


func tomar_dano(cantidad: int, desde: Vector2) -> void:
    """Recibe daño externo (enemigos, trampas). Gestiona estados y i-frames."""
    if estado in ["dash", "dolor", "muerto"]:
        return
    var d: int = maxi(int(round(cantidad * pow(0.88, _cuenta_perk("armadura")) * (1.0 - (_stats_item("armadura") + float(_clase().get("armadura", 0))) / 100.0))), 1)
    if not health.recibir_dano(d):
        return
    estado = "dolor"
    hitbox_ataque.monitoring = false
    hitbox_ataque.position = Vector2.ZERO
    hitbox_ataque.scale = Vector2.ONE
    spin_hitbox.monitoring = false
    _paso_combo = 0
    _conteo_combo = 0
    combo_cambio.emit(0)
    _knockback = (global_position - desde).normalized() * 320
    health.establecer_invulnerable(true)
    AudioManager.play_sfx("hit_player")
    sprite.modulate = Color(2, 0.5, 0.5)
    CombatFX.shake(0.6, 0.2)
    CombatFX.numero_dano(str(d), global_position, Color(1, 0.4, 0.3))
    get_tree().create_timer(0.1).timeout.connect(func():
        if is_instance_valid(self):
            sprite.modulate = Color.WHITE)
    get_tree().create_timer(DURACION_DOLOR).timeout.connect(func():
        if estado == "dolor":
            estado = "idle")
    get_tree().create_timer(I_FRAMES_TRAS_DANO).timeout.connect(func():
        if is_instance_valid(self):
            health.establecer_invulnerable(false))


func _procesar_dolor(delta: float) -> void:
    velocity = _knockback
    move_and_slide()
    _knockback = _knockback.move_toward(Vector2.ZERO, 700 * delta)


func _on_murio() -> void:
    if estado == "muerto":
        return
    estado = "muerto"
    set_collision_layer(0)
    set_collision_mask(0)
    murio.emit()