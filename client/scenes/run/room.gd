extends Node2D
## Mazmorra interconectada (Fase 2, rediseño).
## En vez de salas lineales con transición de escena, se construye toda la
## cuadrícula del RunGenerator en una única escena: pasajes abiertos entre
## salas, niebla de exploración, cofres, minimapa y jefe en la sala más lejana.
## Derrotar al jefe marca la run como completa pero puedes seguir explorando.

const SlimeScene: PackedScene = preload("res://scenes/enemies/slime.tscn")
const ArcherScene: PackedScene = preload("res://scenes/enemies/archer.tscn")
const BruteScene: PackedScene = preload("res://scenes/enemies/brute.tscn")
const BossScene: PackedScene = preload("res://scenes/enemies/boss.tscn")
const PillarScene: PackedScene = preload("res://scenes/arena/pillar.tscn")
const ChestScene: PackedScene = preload("res://scenes/run/chest.tscn")

const ROOM_SIZE: float = RunGenerator.ROOM_SIZE
const MITAD: float = RunGenerator.MITAD
const GRID: Vector2i = RunGenerator.GRID
const ANCHO_MUNDO: float = GRID.x * ROOM_SIZE
const ALTO_MUNDO: float = GRID.y * ROOM_SIZE

@onready var player: CharacterBody2D = $Player
@onready var enemies: Node2D = $Enemies
@onready var player_spawn: Marker2D = $PlayerSpawn
@onready var floors: Node2D = $Floors
@onready var walls: Node2D = $Walls
@onready var pillars: Node2D = $Pillars
@onready var covers: Node2D = $Covers
@onready var chests: Node2D = $Chests
@onready var props: Node2D = $Props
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
@onready var minimap: Control = $HUD/Minimap
@onready var status_layer: CanvasLayer = $StatusLayer
@onready var status_clase: Label = $StatusLayer/Panel/V/ClaseLine
@onready var status_text: Label = $StatusLayer/Panel/V/StatusText
@onready var status_perks: Label = $StatusLayer/Panel/V/PerksLine
@onready var inv_layer: CanvasLayer = $InventoryLayer
@onready var inv_items: VBoxContainer = $InventoryLayer/Items
@onready var inv_extra: Button = $InventoryLayer/ExtraButton
@onready var recurso_bar: ProgressBar = $HUD/RecursoBar
@onready var recurso_label: Label = $HUD/RecursoLabel
@onready var skill_bar: HBoxContainer = $HUD/SkillBar

var _restantes: Dictionary = {}
var _covers_por_sala: Dictionary = {}
var _boss_muerto: bool = false
var _skill_buttons: Array[Button] = []


func _ready() -> void:
    # Fallback: si se abre la sala sin run activa (prueba/editor), arranca una.
    if GameManager.run.is_empty():
        GameManager.iniciar_run(12345)

    var cam: Camera2D = $Player/Camera
    cam.limit_left = -int(MITAD)
    cam.limit_top = -int(MITAD)
    cam.limit_right = int((GRID.x - 1) * ROOM_SIZE + MITAD)
    cam.limit_bottom = int((GRID.y - 1) * ROOM_SIZE + MITAD)

    player.global_position = _centro(GameManager.sala_actual) + Vector2(0, 150)
    hud_health.max_value = player.health.maximo
    hud_health.value = player.health.actual
    player.hp_cambio.connect(_on_player_hp)
    player.murio.connect(_on_player_murio)
    player.dash_cambio.connect(func(disponible: bool):
        hud_dash.value = 100.0 if disponible else 0.0)
    player.combo_cambio.connect(func(conteo: int):
        hud_combo.text = "Combo: %d" % conteo if conteo >= 2 else "")
    player.objetivo_cambio.connect(_on_objetivo_cambio)
    player.recurso_cambio.connect(_on_recurso_cambio)
    GameManager.loot_cambiado.connect(func(total: int):
        hud_loot.text = "Oro: %d" % total)
    GameManager.xp_cambio.connect(func(nv: int, x: int, nec: int):
        hud_nivel.text = "Nivel %d · +%d pts" % [nv, GameManager.perk_puntos]
        hud_xp.max_value = nec
        hud_xp.value = x)
    for i in range(_skill_buttons.size()):
        _skill_buttons[i].pressed.connect(_usar_skill.bind(i))
    inv_extra.pressed.connect(_extraer_todo)
    GameManager.mochila_cambio.connect(_actualizar_hud_mochila)
    GameManager.equip_cambio.connect(_actualizar_hud_equip)
    GameManager.fragmentos_cambio.connect(func(v: int):
        hud_fragmentos.text = "Fragmentos: %d" % v)

    hud_nivel.text = "Nivel %d · +%d pts" % [GameManager.nivel, GameManager.perk_puntos]
    hud_xp.max_value = GameManager.xp_necesaria()
    hud_xp.value = GameManager.xp
    _construir_barra_habilidades()
    _actualizar_hud_mochila()
    _actualizar_hud_equip()
    hud_fragmentos.text = "Fragmentos: %d" % GameManager.fragmentos

    _construir_dungeon()
    _explorar_sala(GameManager.sala_actual)
    _actualizar_hud_sala()
    _actualizar_minimapa()


func _process(delta: float) -> void:
    if Input.is_key_pressed(KEY_R) and not inv_layer.visible and not status_layer.visible:
        GameManager.iniciar_run(randi())
        SceneManager.cambiar_a("res://scenes/run/room.tscn")
    if Input.is_action_just_pressed("status") and not inv_layer.visible:
        _toggle_estado()
    if Input.is_action_just_pressed("inventory") and not status_layer.visible:
        _toggle_inventario()
    if Input.is_action_just_pressed("ui_cancel") and inv_layer.visible:
        _cerrar_inventario()
    if Input.is_action_just_pressed("ui_cancel") and status_layer.visible:
        status_layer.hide()
    _actualizar_panel_objetivo(delta)
    _refrescar_barra_habilidades()
    # Detección de la sala actual por la posición del jugador.
    var celda: Vector2i = _celda_de(player.global_position)
    if GameManager.run.has(celda) and celda != GameManager.sala_actual:
        GameManager.entrar_sala(celda)
        _explorar_sala(celda)
        _actualizar_hud_sala()
        _actualizar_minimapa()


# --- Barra de recurso y habilidades -------------------------------------------

func _on_recurso_cambio(actual: int, maximo: int) -> void:
    recurso_bar.max_value = maximo
    recurso_bar.value = actual
    recurso_label.text = "%s: %d/%d" % [player.stats_resumen().get("recurso_nombre", "Recurso"), actual, maximo]


func _construir_barra_habilidades() -> void:
    for hijo in skill_bar.get_children():
        hijo.queue_free()
    _skill_buttons.clear()
    for i in range(player.habilidades.size()):
        var b := Button.new()
        b.custom_minimum_size = Vector2(130, 64)
        b.text = "%d\n%s" % [i + 1, player.habilidades[i].get("nombre", "?")]
        b.add_theme_font_size_override("font_size", 13)
        skill_bar.add_child(b)
        _skill_buttons.append(b)


func _refrescar_barra_habilidades() -> void:
    for i in range(_skill_buttons.size()):
        var cd: float = player._cooldowns_hab[i] if i < player._cooldowns_hab.size() else 0.0
        var coste: float = float(player.habilidades[i].get("coste", 0))
        if cd > 0.0:
            _skill_buttons[i].text = "%d\n%.1fs" % [i + 1, cd]
            _skill_buttons[i].disabled = true
        elif player.recurso_actual < coste:
            _skill_buttons[i].text = "%d\n%s\nFalta %d" % [i + 1, player.habilidades[i].get("nombre", "?"), int(coste - player.recurso_actual)]
            _skill_buttons[i].disabled = true
        else:
            _skill_buttons[i].text = "%d\n%s\n(%d)" % [i + 1, player.habilidades[i].get("nombre", "?"), int(coste)]
            _skill_buttons[i].disabled = false


func _usar_skill(i: int) -> void:
    player._usar_habilidad(i)


# --- Construcción de la mazmorra ---------------------------------------------

func _centro(pos: Vector2i) -> Vector2:
    return Vector2(pos) * ROOM_SIZE


func _celda_de(world_pos: Vector2) -> Vector2i:
    return Vector2i(
        floori(world_pos.x / ROOM_SIZE + 0.5),
        floori(world_pos.y / ROOM_SIZE + 0.5))


func _construir_dungeon() -> void:
    var paleta: Dictionary = RunGenerator.BIOMAS.get(GameManager.bioma, RunGenerator.BIOMAS["cripta"])
    for pos in GameManager.run:
        var cfg: Dictionary = GameManager.run[pos]
        var centro: Vector2 = _centro(pos)
        _construir_suelo(pos, centro, paleta)
        _construir_pilares(centro, paleta)
        for lado in ["N", "S", "E", "O"]:
            if _tiene_vecino(cfg, lado):
                _construir_puerta(centro, lado)
            else:
                _construir_muro(centro, lado, paleta)
        _construir_niebla(pos, centro)
        if cfg.cofre:
            _spawnear_cofre(pos, Vector2(0, 60))


func _rect_sala(centro: Vector2) -> PackedVector2Array:
    return PackedVector2Array([
        centro + Vector2(-MITAD, -MITAD),
        centro + Vector2(MITAD, -MITAD),
        centro + Vector2(MITAD, MITAD),
        centro + Vector2(-MITAD, MITAD),
    ])


func _construir_suelo(pos: Vector2i, centro: Vector2, paleta: Dictionary) -> void:
    var suelo := Polygon2D.new()
    suelo.color = paleta.suelo
    suelo.z_index = -2
    suelo.polygon = _rect_sala(centro)
    floors.add_child(suelo)


func _construir_pilares(centro: Vector2, paleta: Dictionary) -> void:
    for corner in [Vector2(-260, -260), Vector2(260, -260), Vector2(260, 260), Vector2(-260, 260)]:
        var p: StaticBody2D = PillarScene.instantiate()
        p.position = centro + corner
        p.get_node("Visual").color = paleta.pilar
        pillars.add_child(p)


func _tiene_vecino(cfg: Dictionary, lado: String) -> bool:
    var d: Vector2i
    match lado:
        "N":
            d = Vector2i(0, -1)
        "S":
            d = Vector2i(0, 1)
        "E":
            d = Vector2i(1, 0)
        "O":
            d = Vector2i(-1, 0)
    return (cfg.pos + d) in cfg.vecinos


func _construir_muro(centro: Vector2, lado: String, paleta: Dictionary) -> void:
    var wall := StaticBody2D.new()
    wall.collision_layer = 4
    wall.collision_mask = 0
    var vis := Polygon2D.new()
    vis.color = paleta.pared
    wall.add_child(vis)
    var col := CollisionShape2D.new()
    wall.add_child(col)
    var shape := RectangleShape2D.new()
    col.shape = shape
    var p: Vector2
    match lado:
        "N":
            p = Vector2(0, -MITAD + 20)
            shape.size = Vector2(ROOM_SIZE, 40)
            vis.polygon = PackedVector2Array([
                Vector2(-MITAD, -MITAD), Vector2(MITAD, -MITAD),
                Vector2(MITAD, -MITAD + 40), Vector2(-MITAD, -MITAD + 40)])
        "S":
            p = Vector2(0, MITAD - 20)
            shape.size = Vector2(ROOM_SIZE, 40)
            vis.polygon = PackedVector2Array([
                Vector2(-MITAD, MITAD), Vector2(MITAD, MITAD),
                Vector2(MITAD, MITAD - 40), Vector2(-MITAD, MITAD - 40)])
        "E":
            p = Vector2(MITAD - 20, 0)
            shape.size = Vector2(40, ROOM_SIZE)
            vis.polygon = PackedVector2Array([
                Vector2(MITAD, -MITAD), Vector2(MITAD, MITAD),
                Vector2(MITAD - 40, MITAD), Vector2(MITAD - 40, -MITAD)])
        "O":
            p = Vector2(-MITAD + 20, 0)
            shape.size = Vector2(40, ROOM_SIZE)
            vis.polygon = PackedVector2Array([
                Vector2(-MITAD, -MITAD), Vector2(-MITAD, MITAD),
                Vector2(-MITAD + 40, MITAD), Vector2(-MITAD + 40, -MITAD)])
    wall.position = centro + p
    walls.add_child(wall)


func _construir_puerta(centro: Vector2, lado: String) -> void:
    """Umbral visible que marca el pasaje abierto entre dos salas."""
    var umbral := Polygon2D.new()
    umbral.color = Color(0.85, 0.7, 0.4, 0.7)
    umbral.z_index = -1
    match lado:
        "N":
            umbral.polygon = PackedVector2Array([
                Vector2(-70, -MITAD), Vector2(70, -MITAD),
                Vector2(70, -MITAD + 12), Vector2(-70, -MITAD + 12)])
        "S":
            umbral.polygon = PackedVector2Array([
                Vector2(-70, MITAD), Vector2(70, MITAD),
                Vector2(70, MITAD - 12), Vector2(-70, MITAD - 12)])
        "E":
            umbral.polygon = PackedVector2Array([
                Vector2(MITAD, -70), Vector2(MITAD, 70),
                Vector2(MITAD - 12, 70), Vector2(MITAD - 12, -70)])
        "O":
            umbral.polygon = PackedVector2Array([
                Vector2(-MITAD, -70), Vector2(-MITAD, 70),
                Vector2(-MITAD + 12, 70), Vector2(-MITAD + 12, -70)])
    umbral.position = centro
    props.add_child(umbral)


func _construir_niebla(pos: Vector2i, centro: Vector2) -> void:
    var cover := Polygon2D.new()
    cover.color = Color(0, 0, 0, 0.9)
    cover.z_index = -1
    cover.polygon = _rect_sala(centro)
    covers.add_child(cover)
    _covers_por_sala[pos] = cover


# --- Exploración y enemigos ---------------------------------------------------

func _explorar_sala(pos: Vector2i) -> void:
    var cfg: Dictionary = GameManager.run[pos]
    if cfg.explorada:
        return
    cfg.explorada = true
    if _covers_por_sala.has(pos):
        _covers_por_sala[pos].visible = false
    if not cfg.limpiada:
        _armar_sala(pos)
    _actualizar_minimapa()


func _armar_sala(pos: Vector2i) -> void:
    var cfg: Dictionary = GameManager.run[pos]
    var centro: Vector2 = _centro(pos)
    var n: int = 0
    for grupo in cfg.get("enemigos", []):
        var escena: PackedScene = _escena_para(grupo.tipo)
        for i in range(grupo.cantidad):
            var enemigo: CharacterBody2D = escena.instantiate()
            enemigo.global_position = centro + _spawn_offset(i, grupo.cantidad)
            enemigo.jugador = player
            enemigo.muerto.connect(_on_enemigo_muerto.bind(pos))
            if grupo.tipo == "boss":
                enemigo.patron = _boss_para_bioma(GameManager.bioma)
                enemigo.profundidad = cfg.profundidad
            enemies.add_child(enemigo)
            if grupo.tipo == "boss":
                _configurar_boss(enemigo)
            else:
                enemigo.escalar(cfg.profundidad)
            n += 1
    _restantes[pos] = n
    _refrescar_enemigos_hud()


func _spawn_offset(i: int, total: int) -> Vector2:
    var ang: float = TAU * (i + 0.5) / maxi(total, 1)
    return Vector2.from_angle(ang) * 180.0 + Vector2(0, 40)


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


func _on_enemigo_muerto(_posicion: Vector2, pos: Vector2i) -> void:
    _restantes[pos] = maxi(_restantes.get(pos, 0) - 1, 0)
    _refrescar_enemigos_hud()
    var cfg: Dictionary = GameManager.run[pos]
    if _restantes[pos] == 0 and not cfg.limpiada:
        cfg.limpiada = true
        CombatFX.numero_dano("SALA DESPEJADA", player.global_position, Color(0.5, 1, 0.5))
        if cfg.tipo == "boss":
            _spawnear_cofre(pos, Vector2(0, 40))
            _on_boss_muerto(pos)
        elif cfg.tipo in ["combat", "elite"]:
            _recompensa_sala(pos, cfg)
        _actualizar_minimapa()


func _recompensa_sala(pos: Vector2i, cfg: Dictionary) -> void:
    var suelta: bool = cfg.tipo == "elite"
    if not suelta:
        var r: int = absi(pos.x * 7 + pos.y * 13) % 100
        suelta = r < 30
    if suelta:
        _spawnear_cofre(pos, Vector2(0, 40))


func _spawnear_cofre(pos: Vector2i, offset: Vector2) -> void:
    var c: Node2D = ChestScene.instantiate()
    c.profundidad = GameManager.run[pos].profundidad
    c.position = _centro(pos) + offset
    chests.add_child(c)


func _on_boss_muerto(_pos: Vector2i) -> void:
    if _boss_muerto:
        return
    _boss_muerto = true
    boss_label.hide()
    end_label.text = "RUN COMPLETA — el jefe ha caído.\nSigue explorando o pulsa R para otra run."
    end_label.show()
    CombatFX.numero_dano("JEFE DERROTADO", player.global_position, Color(1, 0.9, 0.5))


func _refrescar_enemigos_hud() -> void:
    hud_enemy.text = "Enemigos: %d" % _restantes.get(GameManager.sala_actual, 0)


func _actualizar_hud_sala() -> void:
    var cfg: Dictionary = GameManager.sala_config()
    var paleta: Dictionary = RunGenerator.BIOMAS.get(GameManager.bioma, RunGenerator.BIOMAS["cripta"])
    var n: int = GameManager.sala_actual.x * GRID.y + GameManager.sala_actual.y + 1
    hud_room.text = "%s — %s — Sala %d/%d (%d,%d)" % [
        paleta.nombre, _tipo_nombre(cfg.tipo), n, GameManager.run.size(),
        GameManager.sala_actual.x, GameManager.sala_actual.y]
    _refrescar_enemigos_hud()


func _actualizar_minimapa() -> void:
    minimap.actualizar(GameManager.run, GameManager.sala_actual, GameManager.jefe)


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
        "treasure":
            return "Tesoro"
        "start":
            return "Inicio"
        "boss":
            return "Jefe"
        _:
            return "Sala"


func _bioma_nombre() -> String:
    return RunGenerator.BIOMAS.get(GameManager.bioma, RunGenerator.BIOMAS["cripta"]).get("nombre", "Cripta")


# --- Jugador ------------------------------------------------------------------

func _on_player_hp(actual: int, maximo: int) -> void:
    hud_health.max_value = maximo
    hud_health.value = actual


func _on_player_murio() -> void:
    player.hide()
    CombatFX.numero_dano("HAS MUERTO", player.global_position, Color.WHITE)
    get_tree().create_timer(1.5).timeout.connect(_respawn_jugador)


func _respawn_jugador() -> void:
    player.global_position = _centro(GameManager.sala_actual) + Vector2(0, 150)
    player.health.curar(player.health.maximo)
    player.estado = "idle"
    player.set_collision_layer(1)
    player.set_collision_mask(4)
    player.show()


# --- Inventario --------------------------------------------------------------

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
    status_clase.text = "%s — Nivel %d — +%d pts de árbol" % [clase_info.nombre, GameManager.nivel, GameManager.perk_puntos]
    status_clase.add_theme_color_override("font_color", clase_info.color)
    var s: Dictionary = player.stats_resumen()
    var lineas: Array[String] = [
        "Vida: %d / %d" % [s.vida_actual, s.vida_max],
        "Daño básico: %d   Daño giro: %d" % [s.dano_basico, s.dano_giro],
        "Crítico: %.0f%%" % s.crit,
        "Velocidad: %.0f" % s.velocidad,
        "Reducción de daño: %.0f%%" % s.armadura,
        "Recarga dash: %.2fs" % s.dash_cd,
        "%s: %d / %d" % [s.recurso_nombre, s.recurso_actual, s.recurso_max],
    ]
    if s.elemento != "":
        lineas.append("Elemento activo: %s" % s.elemento.capitalize())
    if s.regen > 0:
        lineas.append("Regeneración: +%d PV/s" % s.regen)
    if s.vampiro > 0:
        lineas.append("Robavida: +%d PV por golpe" % s.vampiro)
    lineas.append("XP ganada: x%.2f" % s.xp_mult)
    status_text.text = "\n".join(lineas)
    var partes: Array[String] = []
    for id_nodo in GameManager.nodos:
        var info: Dictionary = GameManager.arbol_clase().get(id_nodo, {})
        if not info.is_empty():
            partes.append(info.get("nombre", id_nodo))
    status_perks.text = "Nodos: " + (", ".join(partes) if not partes.is_empty() else "ninguno")