extends Node2D
## Sala de la run (Fase 2). Se genera a partir de la configuración del
## RunGenerator: enemigos escalados por profundidad y salida al despejarla.
## La última sala es el jefe (placeholder: bruto gigante).

const SlimeScene: PackedScene = preload("res://scenes/enemies/slime.tscn")
const ArcherScene: PackedScene = preload("res://scenes/enemies/archer.tscn")
const BruteScene: PackedScene = preload("res://scenes/enemies/brute.tscn")
const ExitDoorScene: PackedScene = preload("res://scenes/run/exit_door.tscn")
const ANCHO_MUNDO: float = 1600.0
const ALTO_MUNDO: float = 900.0

@onready var player: CharacterBody2D = $Player
@onready var enemies: Node2D = $Enemies
@onready var player_spawn: Marker2D = $PlayerSpawn
@onready var enemy_spawns: Node2D = $EnemySpawns
@onready var archer_spawns: Node2D = $ArcherSpawns
@onready var brute_spawns: Node2D = $BruteSpawns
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
@onready var perk_layer: CanvasLayer = $PerkLayer
@onready var perk_title: Label = $PerkLayer/Title
@onready var perk_buttons: Array = [
    $PerkLayer/Button1,
    $PerkLayer/Button2,
    $PerkLayer/Button3,
]

var restantes: int = 0
var _config: Dictionary = {}
var _sala_abierta: bool = true
var _opciones: Array[String] = []


func _ready() -> void:
    # Fallback: si se abre la sala sin run activa (prueba/editor), arranca una.
    if GameManager.run.is_empty():
        GameManager.iniciar_run(12345)
    _config = GameManager.sala_config()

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
    GameManager.loot_cambiado.connect(func(total: int):
        hud_loot.text = "Oro: %d" % total)
    GameManager.xp_cambio.connect(func(nv: int, x: int, nec: int):
        hud_nivel.text = "Nivel %d" % nv
        hud_xp.max_value = nec
        hud_xp.value = x)
    GameManager.perk_disponible.connect(_on_perk_disponible)
    for i in range(perk_buttons.size()):
        perk_buttons[i].pressed.connect(func(): _seleccionar_perk(i))

    hud_nivel.text = "Nivel %d" % GameManager.nivel
    hud_xp.max_value = GameManager.xp_necesaria()
    hud_xp.value = GameManager.xp

    if _config.tipo == "boss":
        hud_room.text = "JEFE — Sala %d/%d" % [GameManager.sala_actual + 1, GameManager.run.size()]
    else:
        hud_room.text = "%s — Sala %d/%d" % [
            _tipo_nombre(_config.tipo), GameManager.sala_actual + 1, GameManager.run.size()]
    _armar_sala()


func _process(delta: float) -> void:
    if Input.is_key_pressed(KEY_R):
        GameManager.iniciar_run(randi())
        SceneManager.cambiar_a("res://scenes/run/room.tscn")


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
            enemies.add_child(enemigo)
            # health (@onready) solo existe tras add_child.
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
        "brute", "boss":
            return BruteScene
        _:
            return SlimeScene


func _markers_para(tipo: String) -> Node2D:
    match tipo:
        "archer":
            return archer_spawns
        "brute", "boss":
            return brute_spawns
        _:
            return enemy_spawns


func _configurar_boss(boss: CharacterBody2D) -> void:
    boss.health.maximo = 400
    boss.health.actual = 400
    boss.dano = 30
    boss.velocidad = 85
    boss.radio_vision = 420.0
    boss.radio_deteccion_cercana = 70.0
    boss.sprite.scale = Vector2(2.8, 2.8)
    boss.sprite.modulate = Color(1, 0.25, 0.25)
    boss.xp_valor = 150
    boss_label.show()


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