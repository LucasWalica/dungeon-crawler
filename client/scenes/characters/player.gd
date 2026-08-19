extends CharacterBody2D
## Control del personaje del jugador.
##
## Movimiento WASD + ratón (clic derecho mueve, el cursor apunta), dash con
## i-frames, ataque básico (melee de 3 golpes o disparo según la clase) con
## clic izquierdo, recurso de clase (Furia/Energía/Maná/Carga) y habilidades
## activas en las teclas 1-9 definidas por el kit de cada clase.

signal hp_cambio(actual: int, maximo: int)
signal murio
signal dash_cambio(disponible: bool)
signal combo_cambio(conteo: int)
signal objetivo_cambio(objetivo: Node2D)
signal recurso_cambio(actual: int, maximo: int)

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
const TIEMPO_COMBO: float = 2.5
const DANO_BASICO_RANGO: int = 10
const CD_BASICO_RANGO: float = 0.45
const DANO_EMBESTIDA: int = 26
const RADIO_EMBESTIDA: float = 90.0
const RADIO_AOE: float = 140.0
const RADIO_CONO: float = 110.0
const CURACION_BENDICION: int = 40
const DURACION_IRA: float = 6.0
const DURACION_ESCUDO: float = 2.0
const ELEMENTOS: Array[String] = ["fuego", "hielo", "rayo"]

const BoltScene: PackedScene = preload("res://scenes/effects/player_bolt.tscn")
const ZonaScene: PackedScene = preload("res://scenes/effects/zona_elemental.tscn")

@onready var sprite: Sprite2D = $Sprite
@onready var hitbox_ataque: Area2D = $AttackHitbox
@onready var spin_hitbox: Area2D = $SpinHitbox
@onready var health: Health = $Health

var facing: Vector2 = Vector2.DOWN
var estado: String = "idle"
var dash_disponible: bool = true
var objetivo: Node2D
var recurso_actual: float = 0.0
var recurso_max: float = 100.0
var habilidades: Array = []
var elemento: String = "fuego"
var _cooldowns_hab: Array[float] = []
var _marker: Label
var _t_regen: float = 0.0
var _t_objetivo: float = 0.0
var _knockback: Vector2 = Vector2.ZERO
var _golpeados: Array = []
var _golpeados_giro: Array = []
var _paso_combo: int = 0
var _ataque_timer: float = 0.0
var _ventana_combo: float = 0.0
var _giro_timer: float = 0.0
var _conteo_combo: int = 0
var _combo_timer: float = 0.0
var _dir_dash: Vector2 = Vector2.RIGHT
var _cd_basico_rango: float = 0.0
var _buff_dano_restante: float = 0.0
var _prox_crit: bool = false
var _last_recurso: int = -1


func _ready() -> void:
    add_to_group("player")
    health.changed.connect(func(a: int, m: int): hp_cambio.emit(a, m))
    health.murio.connect(_on_murio)
    hitbox_ataque.body_entered.connect(_on_attack_hit)
    spin_hitbox.body_entered.connect(_on_spin_hit)
    GameManager.perk_cambio.connect(_recalcular_mods)
    GameManager.equip_cambio.connect(_recalcular_mods)
    GameManager.clase_cambio.connect(_aplicar_clase)
    _marker = Label.new()
    _marker.text = "▼"
    _marker.z_index = 20
    _marker.add_theme_font_size_override("font_size", 18)
    _marker.add_theme_color_override("font_color", Color(1, 0.85, 0.3))
    _marker.visible = false
    add_child(_marker)
    _cargar_kit()
    _aplicar_clase()
    _recalcular_mods()


func _clase() -> Dictionary:
    return GameManager.CLASES.get(GameManager.clase, GameManager.CLASES["guerrero"])


func _aplicar_clase() -> void:
    """Tinte visual según la clase y recálculo de stats y kit."""
    modulate = _clase().color
    _cargar_kit()
    _recalcular_mods()


func _cargar_kit() -> void:
    habilidades = (_clase().get("habilidades", []) as Array).duplicate()
    _cooldowns_hab.resize(habilidades.size())
    for i in range(_cooldowns_hab.size()):
        _cooldowns_hab[i] = 0.0


func _stats_arbol() -> Dictionary:
    return GameManager.stats_arbol()


func _stats_item(id: String) -> float:
    return float(GameManager.stats_equipadas().get(id, 0))


func _probabilidad_crit() -> float:
    var s: Dictionary = _stats_arbol()
    return _stats_item("crit") + float(_clase().get("crit", 0)) + float(s.get("crit", 0))


func _aplicar_crit(base: int) -> int:
    """Aplica crítico (clase + árbol + equipo + elemento rayo del druida)."""
    var extra_rayo: float = 15.0 if (GameManager.clase == "druida" and elemento == "rayo") else 0.0
    if _prox_crit or randf() * 100.0 < _probabilidad_crit() + extra_rayo:
        _prox_crit = false
        return base * 2
    return base


func _buff_dano_mul() -> float:
    return 1.0 + 0.5 if _buff_dano_restante > 0.0 else 1.0


func _recalcular_mods() -> void:
    """Reaplica vida máxima y recurso según clase, árbol y equipo."""
    var s: Dictionary = _stats_arbol()
    var nuevo_maximo: int = maxi(100 + int(_clase().get("vida", 0)) + int(s.get("vida", 0)) + int(_stats_item("vida")), 1)
    var delta: int = nuevo_maximo - health.maximo
    health.maximo = nuevo_maximo
    if delta > 0:
        health.actual = mini(health.actual + delta, health.maximo)
        hp_cambio.emit(health.actual, health.maximo)
    recurso_max = float(_clase().get("recurso", {}).get("max", 100)) + float(s.get("recurso_max", 0))
    recurso_actual = minf(recurso_actual, recurso_max)
    _emit_recurso()


func _recurso_info() -> Dictionary:
    return _clase().get("recurso", {"nombre": "Recurso", "max": 100, "regen": 0.0, "ataque": 0, "danio": 0})


func _physics_process(delta: float) -> void:
    if _conteo_combo > 0:
        _combo_timer -= delta
        if _combo_timer <= 0.0:
            _conteo_combo = 0
            combo_cambio.emit(0)
    for i in range(_cooldowns_hab.size()):
        if _cooldowns_hab[i] > 0.0:
            _cooldowns_hab[i] -= delta
    if _buff_dano_restante > 0.0:
        _buff_dano_restante -= delta
    if _cd_basico_rango > 0.0:
        _cd_basico_rango -= delta

    _tick_regen(delta)
    _tick_recurso(delta)
    _t_objetivo -= delta
    if _t_objetivo <= 0.0:
        _t_objetivo = 0.1
        _actualizar_objetivo()
    _actualizar_marcador()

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
    if dir == Vector2.ZERO and Input.is_action_pressed("move_to"):
        var hacia: Vector2 = get_global_mouse_position() - global_position
        if hacia.length() > 24.0:
            dir = hacia.normalized()
    if dir != Vector2.ZERO:
        facing = dir
    var dir_mouse: Vector2 = get_global_mouse_position() - global_position
    if dir == Vector2.ZERO and dir_mouse.length() > 30.0:
        facing = dir_mouse.normalized()
    velocity = dir * _velocidad_actual()
    move_and_slide()

    if Input.is_action_just_pressed("dash") and dash_disponible:
        _empezar_dash()
        return
    if Input.is_action_just_pressed("basic_attack"):
        _atacar_basico()
        return
    for i in range(habilidades.size()):
        if Input.is_action_just_pressed("skill_%d" % (i + 1)):
            _usar_habilidad(i)
            return


func _velocidad_actual() -> float:
    var s: Dictionary = _stats_arbol()
    return VELOCIDAD * (1.0 + s.get("velocidad", 0) / 100.0 + _clase().get("velocidad", 0) / 100.0 + _stats_item("velocidad") / 100.0)


# --- Ataque básico ------------------------------------------------------------

func _atacar_basico() -> void:
    var dir_raton: Vector2 = get_global_mouse_position() - global_position
    if dir_raton.length() > 20.0:
        facing = dir_raton.normalized()
    if _clase().get("arma", "melee") == "rango":
        if _cd_basico_rango > 0.0:
            return
        _cd_basico_rango = CD_BASICO_RANGO
        _disparar(_dano_rango(), false)
        _ganar_recurso("ataque")
        return
    if _ventana_combo > 0.0 and _paso_combo < 2:
        _paso_combo += 1
    else:
        _paso_combo = 0
    _empezar_ataque()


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
        _ventana_combo = VENTANA_COMBO if _paso_combo < 2 else 0.0
        if _paso_combo == 2:
            _paso_combo = 0
        estado = "idle"


func _on_attack_hit(body: Node2D) -> void:
    if body in _golpeados:
        return
    _golpeados.append(body)
    if body.has_method("recibir_dano"):
        _aplicar_golpe(body, _dano_melee(), false)


func _dano_melee() -> int:
    var s: Dictionary = _stats_arbol()
    var base: int = int(round(DANOS_GOLPE[_paso_combo] * (1.0 + s.get("dano", 0) / 100.0 + _clase().get("dano", 0) / 100.0))) + int(_stats_item("dano"))
    return _aplicar_crit(int(round(base * _buff_dano_mul())))


func _dano_rango() -> int:
    var s: Dictionary = _stats_arbol()
    var base: int = int(round(DANO_BASICO_RANGO * (1.0 + s.get("dano", 0) / 100.0 + _clase().get("dano", 0) / 100.0))) + int(_stats_item("dano"))
    if GameManager.clase == "druida" and elemento == "fuego":
        base = int(round(base * 1.25))
    return _aplicar_crit(int(round(base * _buff_dano_mul())))


func _disparar(dano: int, perfora: bool, desvio: float = 0.0) -> void:
    var bolt: Area2D = BoltScene.instantiate()
    bolt.dano = dano
    bolt.perfora = perfora
    bolt.elemento = elemento if GameManager.clase == "druida" else ""
    bolt.direccion = facing.rotated(deg_to_rad(desvio))
    get_tree().current_scene.add_child(bolt)
    bolt.global_position = global_position + facing * 24


# --- Giro ---------------------------------------------------------------------

func _empezar_giro() -> void:
    if estado != "idle":
        return
    estado = "giro"
    _golpeados_giro.clear()
    spin_hitbox.monitoring = true
    _giro_timer = DURACION_GIRO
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
        _aplicar_golpe(body, _dano_giro(), false)


func _dano_giro() -> int:
    var s: Dictionary = _stats_arbol()
    var base: int = int(round(DANO_GIRO * (1.0 + s.get("dano_giro", 0) / 100.0)))
    base = int(round(base * (1.0 + s.get("dano", 0) / 100.0 + _clase().get("dano", 0) / 100.0))) + int(_stats_item("dano"))
    return _aplicar_crit(int(round(base * _buff_dano_mul())))


func _aplicar_golpe(body: Node2D, dano: int, aturdir: bool) -> void:
    body.recibir_dano(dano, global_position)
    AudioManager.play_sfx("hit_enemy")
    _curar_por_golpe()
    _ganar_recurso("ataque")
    _conteo_combo += 1
    _combo_timer = TIEMPO_COMBO
    combo_cambio.emit(_conteo_combo)
    if aturdir and body.has_method("_aplicar_buff"):
        body._aplicar_buff("aturdido", "Aturdido", 1.2, Color(1, 1, 0.6))


# --- Dash ---------------------------------------------------------------------

func _empezar_dash() -> void:
    estado = "dash"
    _dir_dash = facing
    dash_disponible = false
    dash_cambio.emit(false)
    AudioManager.play_sfx("dash")
    health.establecer_invulnerable(true)
    get_tree().create_timer(COOLDOWN_DASH * (1.0 - (_stats_arbol().get("dash_cd", 0) + _stats_item("dash_cd")) / 100.0)).timeout.connect(func():
        dash_disponible = true
        dash_cambio.emit(true))
    get_tree().create_timer(DURACION_DASH).timeout.connect(_terminar_dash)


func _terminar_dash() -> void:
    if estado == "dash":
        estado = "idle"
    get_tree().create_timer(0.12).timeout.connect(func():
        if is_instance_valid(self):
            health.establecer_invulnerable(false))


func _procesar_dash(delta: float) -> void:
    velocity = _dir_dash * VELOCIDAD_DASH
    move_and_slide()


func _empezar_finta() -> void:
    """Esquiva del pícaro: retrocede con inmunidad y garantiza el próximo crítico."""
    estado = "dash"
    _dir_dash = -facing
    _prox_crit = true
    health.establecer_invulnerable(true)
    AudioManager.play_sfx("dash")
    get_tree().create_timer(0.18).timeout.connect(_terminar_finta)


func _terminar_finta() -> void:
    if estado == "dash":
        estado = "idle"
    get_tree().create_timer(0.4).timeout.connect(func():
        if is_instance_valid(self):
            health.establecer_invulnerable(false))


# --- Habilidades (teclas 1-9) -------------------------------------------------

func _usar_habilidad(i: int) -> void:
    if estado != "idle":
        return
    if i < 0 or i >= habilidades.size():
        return
    var hab: Dictionary = habilidades[i]
    if _cooldowns_hab[i] > 0.0:
        return
    if recurso_actual < float(hab.get("coste", 0)):
        return
    recurso_actual -= float(hab.get("coste", 0))
    _emit_recurso()
    _cooldowns_hab[i] = float(hab.get("cooldown", 1.0)) * (1.0 - _stats_arbol().get("skill_cd", 0) / 100.0)
    match hab.get("tipo", ""):
        "dash_golpe":
            _skill_dash_golpe()
        "giro":
            _empezar_giro()
        "buff":
            _buff_dano_restante = DURACION_IRA
            CombatFX.numero_dano("IRA", global_position + Vector2(0, -40), Color(1, 0.4, 0.2))
        "proyectil_perforante":
            _disparar(int(round(_dano_rango() * 2.0)), true)
        "proyectiles_abanico":
            _disparar(_dano_rango(), false, -8)
            _disparar(_dano_rango(), false, 8)
        "finta":
            _empezar_finta()
        "aoe_cura":
            _skill_aoe_cura()
        "cura":
            _curar_pv(_curar_base(CURACION_BENDICION))
            CombatFX.numero_dano("+%d" % _curar_base(CURACION_BENDICION), global_position + Vector2(0, -40), Color(0.5, 1, 0.5))
        "escudo":
            _skill_escudo()
        "cono":
            _skill_cono()
        "elemento":
            _cambiar_elemento()
        "zona":
            _skill_zona()
    AudioManager.play_sfx("attack_swing")


func _skill_dash_golpe() -> void:
    var pos: Vector2 = global_position + facing * RADIO_EMBESTIDA * 0.6
    for e in _enemigos_en_radio(pos, RADIO_EMBESTIDA):
        _aplicar_golpe(e, _aplicar_crit(DANO_EMBESTIDA), true)
    _dir_dash = facing
    _empezar_dash()


func _skill_aoe_cura() -> void:
    var pos: Vector2 = get_global_mouse_position()
    for e in _enemigos_en_radio(pos, RADIO_AOE):
        _aplicar_golpe(e, _aplicar_crit(int(round(_dano_rango() * 2.0))), false)
    _curar_pv(_curar_base(30))
    CombatFX.numero_dano("LUZ", pos, Color(0.95, 0.9, 0.6))


func _skill_cono() -> void:
    var pos: Vector2 = global_position + facing * 60.0
    for e in _enemigos_en_radio(pos, RADIO_CONO):
        var rel: Vector2 = (e.global_position - global_position).normalized()
        if facing.dot(rel) < cos(deg_to_rad(50.0)):
            continue
        _aplicar_golpe(e, _aplicar_crit(int(round(_dano_rango() * 1.6))), false)


func _skill_escudo() -> void:
    health.establecer_invulnerable(true)
    CombatFX.numero_dano("ESCUDO", global_position + Vector2(0, -40), Color(0.8, 0.9, 1.0))
    get_tree().create_timer(DURACION_ESCUDO).timeout.connect(func():
        if is_instance_valid(self):
            health.establecer_invulnerable(false))


func _cambiar_elemento() -> void:
    var idx: int = ELEMENTOS.find(elemento)
    elemento = ELEMENTOS[(idx + 1) % ELEMENTOS.size()]
    var colores := {"fuego": Color(1, 0.4, 0.2), "hielo": Color(0.5, 0.8, 1.0), "rayo": Color(1, 0.9, 0.4)}
    CombatFX.numero_dano(elemento.to_upper(), global_position + Vector2(0, -40), colores.get(elemento, Color.WHITE))


func _skill_zona() -> void:
    var zona: Area2D = ZonaScene.instantiate()
    zona.dano = int(round(_dano_rango() * 1.5))
    zona.elemento = elemento
    get_tree().current_scene.add_child(zona)
    zona.global_position = get_global_mouse_position()


func _enemigos_en_radio(pos: Vector2, radio: float) -> Array:
    var space: PhysicsDirectSpaceState2D = get_world_2d().direct_space_state
    var q := PhysicsShapeQueryParameters2D.new()
    var shape := CircleShape2D.new()
    shape.radius = radio
    q.shape = shape
    q.transform = Transform2D(0, pos)
    q.collision_mask = 2
    q.exclude = [get_rid()]
    var res: Array = []
    for h in space.intersect_shape(q, 16):
        var c = h.get("collider")
        if c and c.is_in_group("enemies") and c.has_method("recibir_dano"):
            res.append(c)
    return res


# --- Recurso de clase ---------------------------------------------------------

func _tick_recurso(delta: float) -> void:
    var info: Dictionary = _recurso_info()
    var s: Dictionary = _stats_arbol()
    var regen: float = float(info.get("regen", 0)) + float(s.get("recurso_regen", 0))
    if regen > 0.0:
        recurso_actual = minf(recurso_actual + regen * delta, recurso_max)
        _emit_recurso()


func _ganar_recurso(tipo: String) -> void:
    var info: Dictionary = _recurso_info()
    var s: Dictionary = _stats_arbol()
    var cantidad: float = 0.0
    match tipo:
        "ataque":
            cantidad = float(info.get("ataque", 0)) + float(s.get("recurso_ataque", 0))
        "danio":
            cantidad = float(info.get("danio", 0)) + float(s.get("recurso_danio", 0))
    recurso_actual = minf(recurso_actual + cantidad, recurso_max)
    _emit_recurso()


func _emit_recurso() -> void:
    var entero: int = int(recurso_actual)
    if entero != _last_recurso:
        _last_recurso = entero
        recurso_cambio.emit(entero, int(recurso_max))


# --- Daño recibido ------------------------------------------------------------

func tomar_dano(cantidad: int, desde: Vector2) -> void:
    """Recibe daño externo (enemigos, trampas). Gestiona estados y i-frames."""
    if estado in ["dash", "dolor", "muerto"]:
        return
    var s: Dictionary = _stats_arbol()
    var d: int = maxi(int(round(cantidad * (1.0 - (_stats_item("armadura") + float(_clase().get("armadura", 0)) + float(s.get("armadura", 0))) / 100.0))), 1)
    if not health.recibir_dano(d):
        return
    _ganar_recurso("danio")
    if health.actual <= 0:
        # El golpe fue letal: _on_murio ya marcó el estado "muerto".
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


# --- Sostenibilidad -----------------------------------------------------------

func _tick_regen(delta: float) -> void:
    var s: Dictionary = _stats_arbol()
    var pv_por_segundo: float = float(s.get("regen", 0))
    if pv_por_segundo <= 0.0 or estado in ["muerto"]:
        return
    _t_regen += delta * pv_por_segundo
    if _t_regen >= 1.0:
        var cantidad: int = int(_t_regen)
        _t_regen -= cantidad
        health.curar(cantidad)
        hp_cambio.emit(health.actual, health.maximo)


func _curar_por_golpe() -> void:
    var v: int = int(_stats_arbol().get("vampiro", 0))
    if v > 0:
        health.curar(v)
        hp_cambio.emit(health.actual, health.maximo)


func _curar_pv(cantidad: int) -> void:
    health.curar(cantidad)
    hp_cambio.emit(health.actual, health.maximo)


func _curar_base(base: int) -> int:
    return int(round(base * (1.0 + _stats_arbol().get("cura", 0) / 100.0)))


# --- Objetivo (rival apuntado) ------------------------------------------------

func _actualizar_objetivo() -> void:
    var mejor: Node2D = null
    var mejor_puntuacion: float = INF
    for enemigo in get_tree().get_nodes_in_group("enemies"):
        if not is_instance_valid(enemigo):
            continue
        if enemigo.get("health") and enemigo.health.actual <= 0:
            continue
        var dir: Vector2 = enemigo.global_position - global_position
        var dist: float = dir.length()
        if dist > 620.0 or dist < 1.0:
            continue
        var angulo: float = abs(facing.angle_to(dir.normalized()))
        if angulo > deg_to_rad(70.0):
            continue
        var puntuacion: float = angulo + dist / 620.0 * 0.4
        if puntuacion < mejor_puntuacion:
            mejor_puntuacion = puntuacion
            mejor = enemigo
    if objetivo != mejor:
        objetivo = mejor
        objetivo_cambio.emit(objetivo)


func _actualizar_marcador() -> void:
    if not _marker:
        return
    var visible: bool = is_instance_valid(objetivo)
    _marker.visible = visible
    if visible:
        _marker.global_position = objetivo.global_position + Vector2(0, -54)


# --- Resumen de estado (para el panel del personaje) --------------------------

func stats_resumen() -> Dictionary:
    var s: Dictionary = _stats_arbol()
    var clase_info: Dictionary = _clase()
    var cuenta_armadura: int = int(s.get("armadura", 0))
    var es_rango: bool = clase_info.get("arma", "melee") == "rango"
    var dano_basico: int = _dano_rango() if es_rango else _dano_melee()
    return {
        "vida_max": health.maximo,
        "vida_actual": health.actual,
        "dano_basico": dano_basico,
        "dano_giro": _dano_giro(),
        "velocidad": _velocidad_actual(),
        "crit": _probabilidad_crit(),
        "armadura": _stats_item("armadura") + float(clase_info.get("armadura", 0)) + cuenta_armadura,
        "dash_cd": COOLDOWN_DASH * (1.0 - (s.get("dash_cd", 0) + _stats_item("dash_cd")) / 100.0),
        "regen": s.get("regen", 0),
        "vampiro": s.get("vampiro", 0),
        "xp_mult": 1.0 + s.get("xp", 0) / 100.0,
        "recurso_nombre": _recurso_info().get("nombre", "Recurso"),
        "recurso_actual": int(recurso_actual),
        "recurso_max": int(recurso_max),
        "elemento": elemento if GameManager.clase == "druida" else "",
    }