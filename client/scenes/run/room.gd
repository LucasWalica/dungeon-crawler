extends Node2D
## Sala de la run (Fase 2). Se genera a partir de la configuración del
## RunGenerator: enemigos escalados por profundidad y salida al despejarla.
## La última sala es el jefe (placeholder: bruto gigante).

const SlimeScene: PackedScene = preload("res://scenes/enemies/slime.tscn")
const ArcherScene: PackedScene = preload("res://scenes/enemies/archer.tscn")
const BruteScene: PackedScene = preload("res://scenes/enemies/brute.tscn")
const BossScene: PackedScene = preload("res://scenes/enemies/boss.tscn")
const ExitDoorScene: PackedScene = preload("res://scenes/run/exit_door.tscn")
const ANCHO_MUNDO: float = 1600.0
const ALTO_MUNDO: float = 900.0

@onready var player: CharacterBody2D = $Player
@onready var enemies: Node2D = $Enemies
@onready var player_spawn: Marker2D = $PlayerSpawn
@onready var enemy_spawns: Node2D = $EnemySpawns
@onready var archer_spawns: Node2D = $ArcherSpawns
@onready var brute_spawns: Node2D = $BruteSpawns
@onready var floor_poly: Polygon2D = $Floor
@onready var walls: Node2D = $Walls
@onready var pillars: Array = [$Pillar1, $Pillar2, $Pillar3, $Pillar4, $Pillar5, $Pillar6]
@onready var hud_health: ProgressBar = $HUD/HealthBar
@onready var hud_dash: ProgressBar = $HUD/DashBar
@onready var hud_loot: Label = $HUD/LootLabel
@onready var hud_enemy: Label = $HUD/EnemyLabel
@onready var hud_combo: Label = $HUD/ComboLabel
@onready var hud_room: Label = $HUD/RoomLabel
@onready var hud_nivel: Label = $HUD/NivelLabel
@onready var hud_xp: ProgressBar = $HUD/XpBar
@onready var boss_label: Label = $HUD/BossLabel
@onready var end_label: Label = $HUD/EndLabel
@onready var hud_mochila: Label = $HUD/MochilaLabel
@onready var hud_equip: Label = $HUD/EquipLabel
@onready var hud_fragmentos: Label = $HUD/FragmentosLabel
@onready var target_name: Label = $HUD/TargetName
@onready var target_hp: ProgressBar = $HUD/TargetHP
@onready var target_buffs: Label = $HUD/TargetBuffs
@onready var status_layer: CanvasLayer = $StatusLayer
@onready var status_clase: Label = $StatusLayer/Panel/V/ClaseLine
@onready var status_text: Label = $StatusLayer/Panel/V/StatusText
@onready var status_perks: Label = $StatusLayer/Panel/V/PerksLine
@onready var perk_layer: CanvasLayer = $PerkLayer
@onready var perk_title: Label = $PerkLayer/Title
@onready var perk_buttons: Array = [
    $PerkLayer/Button1,
    $PerkLayer/Button2,
    $PerkLayer/Button3,
]
@onready var inv_layer: CanvasLayer = $InventoryLayer
@onready var inv_items: VBoxContainer = $InventoryLayer/Items
@onready var inv_extra: Button = $InventoryLayer/ExtraButton

var restantes: int = 0
var _config: Dictionary = {}
var _sala_abierta: bool = true
var _opciones: Array[String] = []


func _ready() -> void:
    # Fallback: si se abre la sala sin run activa (prueba/editor), arranca una.
    if GameManager.run.is_empty():
        GameManager.iniciar_run(12345)
    _config = GameManager.sala_config()
    _aplicar_bioma()

    var cam: Camera2D = $Player/Camera
    cam.limit_left = -int(ANCHO_MUNDO / 2)
    cam.limit_top = -int(ALTO_MUNDO / 2)
    cam.limit_right = int(ANCHO_MUNDO / 2)
    cam.limit_bottom = int(ALTO_MUNDO / 2)

    player.global_position = player_spawn.global_position
    hud_health.max_value = player.health.maximo
    hud_health.value = player.health.actual
    player.hp_cambio.connect(_on_player_hp)
    player.murio.connect(_on_player_murio)
    player.dash_cambio.connect(func(disponible: bool):
        hud_dash.value = 100.0 if disponible else 0.0)
    player.combo_cambio.connect(func(conteo: int):
        hud_combo.text = "Combo: %d" % conteo if conteo >= 2 else "")
    player.objetivo_cambio.connect(_on_objetivo_cambio)
    GameManager.loot_cambiado.connect(func(total: int):
        hud_loot.text = "Oro: %d" % total)
    GameManager.xp_cambio.connect(func(nv: int, x: int, nec: int):
        hud_nivel.text = "Nivel %d" % nv
        hud_xp.max_value = nec
        hud_xp.value = x)
    GameManager.perk_disponible.connect(_on_perk_disponible)
    for i in range(perk_buttons.size()):
        perk_buttons[i].pressed.connect(_seleccionar_perk.bind(i))
    inv_extra.pressed.connect(_extraer_todo)
    GameManager.mochila_cambio.connect(_actualizar_hud_mochila)
    GameManager.equip_cambio.connect(_actualizar_hud_equip)
    GameManager.fragmentos_cambio.connect(func(v: int):
        hud_fragmentos.text = "Fragmentos: %d" % v)

    hud_nivel.text = "Nivel %d" % GameManager.nivel
    hud_xp.max_value = GameManager.xp_necesaria()
    hud_xp.value = GameManager.xp
    _actualizar_hud_mochila()
    _actualizar_hud_equip()
    hud_fragmentos.text = "Fragmentos: %d" % GameManager.fragmentos
    if _config.tipo == "boss":
        hud_room.text = "JEFE — %s — Sala %d/%d" % [
            _bioma_nombre(), GameManager.sala_actual + 1, GameManager.run.size()]
    _armar_sala()


func _bioma_nombre() -> String:
    return RunGenerator.BIOMAS.get(GameManager.bioma, RunGenerator.BIOMAS["cripta"]).get("nombre", "Cripta")


func _process(delta: float) -> void:
    if Input.is_key_pressed(KEY_R) and not inv_layer.visible:
        GameManager.iniciar_run(randi())
        SceneManager.cambiar_a("res://scenes/run/room.tscn")
    if Input.is_action_just_pressed("status") and not perk_layer.visible and not inv_layer.visible:
        _toggle_estado()
    if Input.is_action_just_pressed("inventory") and not perk_layer.visible and not status_layer.visible:
        _toggle_inventario()
    if Input.is_action_just_pressed("ui_cancel") and inv_layer.visible:
        _cerrar_inventario()
    if Input.is_action_just_pressed("ui_cancel") and status_layer.visible:
        status_layer.hide()
    _actualizar_panel_objetivo(delta)


func _armar_sala() -> void:
    restantes = 0
    for grupo in _config.get("enemigos", []):
        var escena: PackedScene = _escena_para(grupo.tipo)
        var markers: Node2D = _markers_para(grupo.tipo)
        for i in range(grupo.cantidad):
            var marker: Marker2D = markers.get_child(i % markers.get_child_count())
            var enemigo: CharacterBody2D = escena.instantiate()
            enemigo.global_position = marker.global_position
            enemigo.jugador = player
            enemigo.muerto.connect(_on_enemigo_muerto)
            if grupo.tipo == "boss":
                # El patrón se configura antes de add_child (se lee en _ready).
                enemigo.patron = _boss_para_bioma(GameManager.bioma)
                enemigo.profundidad = _config.profundidad
            enemies.add_child(enemigo)
            # health/sprite (@onready) solo existen tras add_child.
            if grupo.tipo == "boss":
                _configurar_boss(enemigo)
            else:
                enemigo.escalar(_config.profundidad)
            restantes += 1
    hud_enemy.text = "Enemigos: %d" % restantes


func _escena_para(tipo: String) -> PackedScene:
    match tipo:
        "archer":
            return ArcherScene
        "brute":
            return BruteScene
        "boss":
            return BossScene
        _:
            return SlimeScene


func _boss_para_bioma(bioma: String) -> String:
    match bioma:
        "bosque":
            return "treant"
        "abismo":
            return "forjador"
        _:
            return "lich"


func _markers_para(tipo: String) -> Node2D:
    match tipo:
        "archer":
            return archer_spawns
        "brute", "boss":
            return brute_spawns
        _:
            return enemy_spawns


func _configurar_boss(boss: CharacterBody2D) -> void:
    var hp: int = 400
    match boss.patron:
        "lich":
            hp = 350
        "treant":
            hp = 500
        "forjador":
            hp = 430
    boss.health.maximo = hp
    boss.health.actual = hp
    boss.sprite.scale = Vector2(2.8, 2.8)
    boss.xp_valor = 150
    boss.prob_drop_item = 1.0
    boss.drop_rareza = "epico"
    boss_label.show()


func _aplicar_bioma() -> void:
    """Pinta suelo, paredes y pilares según el bioma de la run."""
    var paleta: Dictionary = RunGenerator.BIOMAS.get(GameManager.bioma, RunGenerator.BIOMAS["cripta"])
    floor_poly.color = paleta.suelo
    for pared in walls.get_children():
        if pared is Polygon2D:
            pared.color = paleta.pared
    for pilar in pillars:
        pilar.get_node("Visual").color = paleta.pilar
    hud_room.text = "%s — %s — Sala %d/%d" % [
        paleta.nombre, _tipo_nombre(_config.tipo), GameManager.sala_actual + 1, GameManager.run.size()]


func _tipo_nombre(tipo: String) -> String:
    match tipo:
        "combat":
            return "Combate"
        "elite":
            return "Élite"
        "event":
            return "Evento"
        "shop":
            return "Tienda"
        "boss":
            return "Jefe"
        _:
            return "Sala"


func _on_enemigo_muerto(posicion: Vector2) -> void:
    restantes -= 1
    hud_enemy.text = "Enemigos: %d" % maxi(restantes, 0)
    if restantes <= 0 and _sala_abierta:
        _sala_abierta = false
        _abrir_salida()


func _abrir_salida() -> void:
    CombatFX.numero_dano("SALA DESPEJADA", player.global_position, Color(0.5, 1, 0.5))
    if _config.tipo == "boss":
        end_label.text = "RUN COMPLETA — pulsa R para otra run"
        end_label.show()
        return
    var door := ExitDoorScene.instantiate()
    add_child(door)
    door.global_position = Vector2(740, 0)


func _on_player_hp(actual: int, maximo: int) -> void:
    hud_health.max_value = maximo
    hud_health.value = actual


# --- Panel del rival objetivo -------------------------------------------------

var _objetivo: Node2D
var _t_refresco_objetivo: float = 0.0


func _on_objetivo_cambio(nodo: Node2D) -> void:
    _objetivo = nodo
    if is_instance_valid(nodo):
        target_name.text = nodo.nombre_entidad() if nodo.has_method("nombre_entidad") else "Enemigo"
        if nodo.get("health"):
            target_hp.max_value = nodo.health.maximo
            target_hp.value = nodo.health.actual
    _actualizar_panel_objetivo(0.0)


func _actualizar_panel_objetivo(delta: float) -> void:
    _t_refresco_objetivo -= delta
    var visible: bool = is_instance_valid(_objetivo)
    target_name.visible = visible
    target_hp.visible = visible
    target_buffs.visible = visible
    if not visible:
        return
    if _t_refresco_objetivo > 0.0:
        return
    _t_refresco_objetivo = 0.1
    if _objetivo.get("health"):
        target_hp.max_value = _objetivo.health.maximo
        target_hp.value = _objetivo.health.actual
    var partes: Array[String] = []
    if _objetivo.has_method("buffs_resumen"):
        for b in _objetivo.buffs_resumen():
            partes.append(b.nombre)
    target_buffs.text = " | ".join(partes)


# --- Panel del estado del personaje -------------------------------------------

func _toggle_estado() -> void:
    status_layer.visible = not status_layer.visible
    if status_layer.visible:
        _refrescar_estado()


func _refrescar_estado() -> void:
    var clase_info: Dictionary = GameManager.CLASES[GameManager.clase]
    status_clase.text = "%s — Nivel %d" % [clase_info.nombre, GameManager.nivel]
    status_clase.add_theme_color_override("font_color", clase_info.color)
    var s: Dictionary = player.stats_resumen()
    var lineas: Array[String] = [
        "Vida: %d / %d" % [s.vida_actual, s.vida_max],
        "Daño (golpe / giro): %d / %d" % [s.dano_golpe, s.dano_giro],
        "Crítico: %.0f%%" % s.crit,
        "Velocidad: %.0f" % s.velocidad,
        "Reducción de daño: %.0f%%" % s.armadura,
        "Recarga dash: %.2fs   Recarga giro: %.2fs" % [s.dash_cd, s.giro_cd],
    ]
    if s.regen > 0:
        lineas.append("Regeneración: +%d PV/s" % s.regen)
    if s.vampiro > 0:
        lineas.append("Robavida: +%d PV por golpe" % s.vampiro)
    lineas.append("XP ganada: x%.2f" % s.xp_mult)
    status_text.text = "\n".join(lineas)
    var partes: Array[String] = []
    for id in GameManager.perks:
        var p: Dictionary = GameManager.PERKS[id]
        partes.append("%s (+%d)" % [p.nombre, GameManager.perk_cuenta(id)])
    status_perks.text = "Perks: " + (", ".join(partes) if not partes.is_empty() else "ninguno")


func _on_player_murio() -> void:
    player.hide()
    CombatFX.numero_dano("HAS MUERTO", player.global_position, Color.WHITE)
    get_tree().create_timer(1.5).timeout.connect(_respawn_jugador)


func _on_perk_disponible() -> void:
    if GameManager.perk_puntos > 0 and not perk_layer.visible:
        _abrir_perks()


func _abrir_perks() -> void:
    get_tree().paused = true
    _opciones = GameManager.perks_disponibles()
    _refrescar_opciones()
    perk_title.text = "Nivel %d — elige un perk" % GameManager.nivel
    perk_layer.show()


func _refrescar_opciones() -> void:
    for i in range(perk_buttons.size()):
        var info: Dictionary = GameManager.PERKS[_opciones[i]]
        perk_buttons[i].text = "%s\n%s" % [info.nombre, info.descripcion]


func _seleccionar_perk(indice: int) -> void:
    GameManager.ganar_perk(_opciones[indice])
    if GameManager.perk_puntos > 0:
        _opciones = GameManager.perks_disponibles()
        _refrescar_opciones()
    else:
        perk_layer.hide()
        get_tree().paused = false


func _respawn_jugador() -> void:
    player.global_position = player_spawn.global_position
    player.health.curar(player.health.maximo)
    player.estado = "idle"
    player.set_collision_layer(1)
    player.set_collision_mask(4)
    player.show()


func _toggle_inventario() -> void:
    if inv_layer.visible:
        _cerrar_inventario()
    else:
        get_tree().paused = true
        _refrescar_inventario()
        inv_layer.show()


func _cerrar_inventario() -> void:
    inv_layer.hide()
    get_tree().paused = false


func _refrescar_inventario() -> void:
    for hijo in inv_items.get_children():
        hijo.queue_free()
    for item in GameManager.mochila:
        inv_items.add_child(_crear_boton_item(item))


func _crear_boton_item(item: Dictionary) -> Button:
    var b := Button.new()
    b.custom_minimum_size = Vector2(400, 44)
    b.alignment = HORIZONTAL_ALIGNMENT_LEFT
    b.text = "%s [%s] (%s)" % [item.nombre, item.raridad, item.slot]
    b.pressed.connect(_equipar_item.bind(item.uid))
    return b


func _equipar_item(uid: int) -> void:
    GameManager.equipar_item_uid(uid)
    _refrescar_inventario()


func _extraer_todo() -> void:
    GameManager.extraer_todo()
    _refrescar_inventario()


func _actualizar_hud_mochila() -> void:
    hud_mochila.text = "Bolsa: %d/%d" % [GameManager.mochila.size(), GameManager.MAX_MOCHILA]


func _actualizar_hud_equip() -> void:
    var s: Dictionary = GameManager.stats_equipadas()
    var piezas: int = 0
    for slot in GameManager.equipadas:
        if not GameManager.equipadas[slot].is_empty():
            piezas += 1
    var partes: Array[String] = []
    if s.dano > 0:
        partes.append("+%d daño" % s.dano)
    if s.vida > 0:
        partes.append("+%d vida" % s.vida)
    if s.velocidad > 0:
        partes.append("+%d%% vel." % s.velocidad)
    if s.armadura > 0:
        partes.append("-%d%% daño recibido" % s.armadura)
    if s.dash_cd > 0:
        partes.append("-%d%% cd dash" % s.dash_cd)
    if s.giro_cd > 0:
        partes.append("-%d%% cd giro" % s.giro_cd)
    if s.crit > 0:
        partes.append("+%d%% crítico" % s.crit)
    if partes.is_empty():
        hud_equip.text = "Equipo: %d/7 piezas — sin bonus" % piezas
    else:
        hud_equip.text = "Equipo: %d/7 piezas — %s" % [piezas, " | ".join(partes)]