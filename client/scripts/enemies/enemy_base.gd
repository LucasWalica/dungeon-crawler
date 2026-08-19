class_name EnemyBase
extends CharacterBody2D
## IA base de enemigos (prototipo Fase 1).
## Sistema de visión (radio + cono + línea de vista), patrulla, aggro al
## recibir daño, memoria de persecución y leash de vuelta a casa.
## Las subclases personalizan el ataque con _puede_atacar/_iniciar_ataque/
## _ejecutar_ataque y configuran sus stats en _preparar.

signal muerto(posicion: Vector2)

const LootScene: PackedScene = preload("res://scenes/effects/loot.tscn")
const HeartScene: PackedScene = preload("res://scenes/effects/heart.tscn")
const ItemDropScene: PackedScene = preload("res://scenes/effects/item_drop.tscn")
const ItemFactoryScript: Script = preload("res://scripts/items/item_factory.gd")
const PROB_CORAZON: float = 0.25

@export var velocidad: float = 130.0
@export var velocidad_patrulla: float = 55.0
@export var radio_vision: float = 280.0
@export var medio_fov: float = 50.0          # grados a cada lado de facing
@export var radio_deteccion_cercana: float = 55.0
@export var dano: int = 10
@export var cooldown_ataque: float = 0.9
@export var rango_ataque: float = 34.0
@export var mantener_distancia: bool = false # kiting (arquero)
@export var distancia_ideal: float = 0.0     # distancia que intenta mantener
@export var xp_valor: int = 10
@export var prob_drop_item: float = 0.0
@export var drop_rareza: String = "raro"
@export var nombre_mostrado: String = "Enemigo"

const DURACION_DOLOR: float = 0.2
const TIEMPO_MEMORIA: float = 2.0
const VELOCIDAD_ESCANEO: float = 1.2
const RADIO_VAGAR: float = 160.0
const PAUSA_PATRULLA_MAX: float = 1.4
const LEASH_RADIO: float = 420.0
const DISTANCIA_HOGAR: float = 60.0
const FUERZA_KNOCKBACK: float = 340.0

var jugador: CharacterBody2D
var facing: Vector2 = Vector2.RIGHT
var estado: String = "idle"
var home_pos: Vector2 = Vector2.ZERO
var buffs: Array[Dictionary] = []
var _buff_label: Label
var _cooldown_ataque: float = 0.0
var _carga_restante: float = 0.0
var _dolor_restante: float = 0.0
var _memoria_restante: float = 0.0
var _espera_restante: float = 0.0
var _wander_target: Vector2 = Vector2.ZERO
var _knockback: Vector2 = Vector2.ZERO
var _muerto: bool = false

@onready var sprite: Sprite2D = $Sprite
@onready var health: Health = $Health
@onready var alert_label: Label = $AlertLabel
@onready var health_bar: ProgressBar = $HealthBar


func _ready() -> void:
    add_to_group("enemies")
    health.murio.connect(_on_murio)
    # La barra de vida solo se muestra tras recibir el primer golpe.
    health.changed.connect(func(actual: int, maximo: int):
        if actual < maximo:
            health_bar.max_value = maximo
            health_bar.value = actual
            health_bar.show())
    home_pos = global_position
    facing = Vector2.RIGHT.rotated(randf_range(0.0, TAU))
    _preparar()
    _buff_label = Label.new()
    _buff_label.add_theme_font_size_override("font_size", 12)
    _buff_label.custom_minimum_size = Vector2(90, 0)
    _buff_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    _buff_label.position = Vector2(-45, -70)
    _buff_label.z_index = 5
    add_child(_buff_label)


## Hook opcional para que las subclases configuren sus stats.
func _preparar() -> void:
    pass


func _physics_process(delta: float) -> void:
    if _muerto:
        return
    _tick_buffs(delta)
    if _cooldown_ataque > 0.0:
        _cooldown_ataque -= delta
    if _dolor_restante > 0.0:
        _procesar_dolor(delta)
        return

    # El sprite mira hacia donde apunta facing (el ojo muestra la dirección).
    sprite.rotation = facing.angle()

    var ve_jugador: bool = _detectar_jugador()
    match estado:
        "idle":
            _procesar_idle(delta, ve_jugador)
        "perseguir":
            _procesar_perseguir(delta, ve_jugador)
        "atacar":
            _procesar_atacar(delta, ve_jugador)
        "volver":
            _procesar_volver(delta, ve_jugador)


func escalar(profundidad: int) -> void:
    """Escala vida y daño según la profundidad de la sala de la run."""
    var hp_mult: float = 1.0 + 0.12 * (profundidad - 1)
    var dmg_mult: float = 1.0 + 0.08 * (profundidad - 1)
    health.maximo = int(round(health.maximo * hp_mult))
    health.actual = health.maximo
    dano = int(round(dano * dmg_mult))


func _detectar_jugador() -> bool:
    if not jugador or not is_instance_valid(jugador):
        return false
    var dir: Vector2 = jugador.global_position - global_position
    var dist: float = dir.length()
    if dist > radio_vision:
        return false
    # Cuerpo a cuerpo: siempre te nota, esté donde esté.
    if dist <= radio_deteccion_cercana:
        return true
    # Cono de visión frontal.
    if abs(facing.angle_to(dir.normalized())) > deg_to_rad(medio_fov):
        return false
    return _tiene_linea_vista(jugador)


func _tiene_linea_vista(objetivo: Node2D) -> bool:
    var space: PhysicsDirectSpaceState2D = get_world_2d().direct_space_state
    var params := PhysicsRayQueryParameters2D.create(
        global_position, objetivo.global_position, 4, [get_rid()])
    return space.intersect_ray(params).is_empty()


func _activar_persecucion() -> void:
    if estado == "perseguir":
        return
    estado = "perseguir"
    _memoria_restante = TIEMPO_MEMORIA
    _mostrar_alerta()


func _mostrar_alerta() -> void:
    alert_label.show()
    get_tree().create_timer(0.6).timeout.connect(func():
        if is_instance_valid(self):
            alert_label.hide())


func _procesar_idle(delta: float, ve_jugador: bool) -> void:
    if ve_jugador:
        _activar_persecucion()
        return
    _procesar_patrulla(delta)


## Velocidad efectiva según buffs (aturdido se queda quieto, ralentizado a medias).
func _velocidad_efectiva(base: float) -> float:
    if _tiene_buff("aturdido"):
        return 0.0
    if _tiene_buff("ralentizar"):
        return base * 0.5
    return base


func _procesar_patrulla(delta: float) -> void:
    if _espera_restante > 0.0:
        # Pausa: escanea girando antes de moverse de nuevo.
        _espera_restante -= delta
        facing = facing.rotated(VELOCIDAD_ESCANEO * delta)
        velocity = Vector2.ZERO
        move_and_slide()
        return

    if _wander_target == Vector2.ZERO or global_position.distance_to(_wander_target) < 8.0:
        _wander_target = Vector2(
            clampf(home_pos.x + randf_range(-RADIO_VAGAR, RADIO_VAGAR), -780, 780),
            clampf(home_pos.y + randf_range(-RADIO_VAGAR, RADIO_VAGAR), -430, 430),
        )
        _espera_restante = randf_range(0.4, PAUSA_PATRULLA_MAX)
        return

    facing = (_wander_target - global_position).normalized()
    velocity = facing * _velocidad_efectiva(velocidad_patrulla)
    move_and_slide()


func _procesar_perseguir(delta: float, ve_jugador: bool) -> void:
    # Leash: demasiado lejos de casa → vuelve.
    if home_pos.distance_to(global_position) > LEASH_RADIO:
        estado = "volver"
        return

    if _tiene_buff("aturdido"):
        velocity = Vector2.ZERO
        move_and_slide()
        return

    if ve_jugador:
        _memoria_restante = TIEMPO_MEMORIA
    else:
        _memoria_restante -= delta
        if _memoria_restante <= 0.0:
            estado = "idle"
            _wander_target = Vector2.ZERO
            velocity = Vector2.ZERO
            move_and_slide()
            return

    facing = (jugador.global_position - global_position).normalized()
    var dist: float = global_position.distance_to(jugador.global_position)
    if _cooldown_ataque <= 0.0 and _puede_atacar(dist):
        _iniciar_ataque()
        return
    var dir_mov: Vector2 = facing
    if mantener_distancia and dist < distancia_ideal:
        dir_mov = -facing
    velocity = dir_mov * _velocidad_efectiva(velocidad) + _knockback
    move_and_slide()
    _knockback = _knockback.move_toward(Vector2.ZERO, 700 * delta)


func _procesar_atacar(delta: float, ve_jugador: bool) -> void:
    if not ve_jugador or not is_instance_valid(jugador):
        estado = "perseguir"
        return
    facing = (jugador.global_position - global_position).normalized()
    velocity = Vector2.ZERO
    move_and_slide()
    _carga_restante -= delta
    if _carga_restante <= 0.0:
        _ejecutar_ataque()
        _cooldown_ataque = cooldown_ataque
        estado = "perseguir"


func _procesar_volver(delta: float, ve_jugador: bool) -> void:
    if ve_jugador:
        _activar_persecucion()
        return
    facing = (home_pos - global_position).normalized()
    velocity = facing * _velocidad_efectiva(velocidad)
    move_and_slide()
    if global_position.distance_to(home_pos) < DISTANCIA_HOGAR:
        estado = "idle"
        _wander_target = Vector2.ZERO
        velocity = Vector2.ZERO


## ¿Puede atacar a esta distancia? (base: melee).
func _puede_atacar(dist: float) -> bool:
    return dist <= rango_ataque


## Comienza el ataque (base: instantáneo; el arquero carga).
func _iniciar_ataque() -> void:
    estado = "atacar"
    _carga_restante = 0.0


## Ejecuta el daño del ataque (base: contacto melee).
func _ejecutar_ataque() -> void:
    if jugador and is_instance_valid(jugador) and jugador.has_method("tomar_dano"):
        jugador.tomar_dano(dano, global_position)
    CombatFX.shake(0.3, 0.15)


func recibir_dano(cantidad: int, desde: Vector2) -> void:
    if _muerto:
        return
    if not health.recibir_dano(int(round(cantidad * _mult_recibido()))):
        return
    _dolor_restante = DURACION_DOLOR
    _knockback = (global_position - desde).normalized() * FUERZA_KNOCKBACK
    sprite.modulate = Color(2, 0.5, 0.5)
    CombatFX.numero_dano(str(cantidad), global_position, Color(1, 0.85, 0.4))
    # Aggro: un golpe siempre te delata, aunque no esté mirando.
    if estado in ["idle", "volver"]:
        facing = (desde - global_position).normalized()
        _activar_persecucion()
    get_tree().create_timer(0.1).timeout.connect(func():
        if is_instance_valid(self):
            sprite.modulate = _tinte_restaurar())


## Color al que vuelve el sprite tras el destello de daño (por defecto blanco).
func _tinte_restaurar() -> Color:
    return Color.WHITE


func _procesar_dolor(delta: float) -> void:
    _dolor_restante -= delta
    velocity = _knockback
    move_and_slide()
    _knockback = _knockback.move_toward(Vector2.ZERO, 700 * delta)


# --- Buffs/estados ------------------------------------------------------------

## Multiplicador de daño recibido (1.0 por defecto; los bosses lo reducen al bufarse).
func _mult_recibido() -> float:
    return 1.0


func _aplicar_buff(id: String, nombre: String, duracion: float, color: Color) -> void:
    for b in buffs:
        if b.id == id:
            b.tiempo = duracion
            _refrescar_buff_label()
            return
    buffs.append({"id": id, "nombre": nombre, "tiempo": duracion, "tiempo_max": duracion, "color": color})
    _refrescar_buff_label()


func _tiene_buff(id: String) -> bool:
    for b in buffs:
        if b.id == id:
            return true
    return false


func _tick_buffs(delta: float) -> void:
    if buffs.is_empty():
        return
    for b in buffs:
        b.tiempo -= delta
    buffs = buffs.filter(func(b: Dictionary) -> bool: return b.tiempo > 0.0)
    _refrescar_buff_label()


func _refrescar_buff_label() -> void:
    if not _buff_label:
        return
    if buffs.is_empty():
        _buff_label.text = ""
        return
    var partes: Array[String] = []
    for b in buffs:
        partes.append(b.nombre)
    _buff_label.text = " | ".join(partes)
    _buff_label.add_theme_color_override("font_color", buffs[0].color)


func buffs_resumen() -> Array[Dictionary]:
    return buffs


func nombre_entidad() -> String:
    return nombre_mostrado


func _on_murio() -> void:
    if _muerto:
        return
    _muerto = true
    set_collision_layer(0)
    set_collision_mask(0)
    AudioManager.play_sfx("enemy_death")
    CombatFX.numero_dano("+%d XP" % xp_valor, global_position + Vector2(0, -24), Color(0.65, 0.75, 1))
    var tw: Tween = create_tween()
    # Ignora la pausa: si otro enemigo muerto sube de nivel y abre el modal de
    # perks (que pausa el árbol), este tween termina igual y la sala se limpia.
    tw.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
    tw.tween_property(sprite, "modulate:a", 0.0, 0.4)
    tw.tween_callback(func():
        muerto.emit(global_position)
        _soltar_loot()
        # El XP se concede al final: subir de nivel abre el modal de perks y
        # pausa el árbol, lo que congelaría este tween (PauseBound) y la señal
        # de muerte nunca llegaría a la sala.
        GameManager.anadir_xp(xp_valor)
        queue_free())


func _soltar_loot() -> void:
    var escena_actual: Node = get_tree().current_scene
    var loot: Area2D = LootScene.instantiate()
    escena_actual.add_child(loot)
    loot.global_position = global_position
    # Probabilidad de soltar un corazón de curación.
    if randf() < PROB_CORAZON:
        var heart: Area2D = HeartScene.instantiate()
        escena_actual.add_child(heart)
        heart.global_position = global_position + Vector2(randf_range(-14, 14), randf_range(-14, 14))
    # Probabilidad de soltar un objeto (según el tipo de enemigo).
    if randf() < prob_drop_item:
        var drop: Area2D = ItemDropScene.instantiate()
        escena_actual.add_child(drop)
        drop.configurar(ItemFactoryScript.new().crear_aleatorio(drop_rareza))
        drop.global_position = global_position + Vector2(randf_range(-14, 14), randf_range(-14, 14))