extends Node2D
## Sala-arena del prototipo (Fase 1).
## Los enemigos (slimes y arqueros) están repartidos por la sala y solo
## atacan cuando detectan al jugador (sistema de visión). Pulsa R para
## rearmar la sala.

const SlimeScene: PackedScene = preload("res://scenes/enemies/slime.tscn")
const ArcherScene: PackedScene = preload("res://scenes/enemies/archer.tscn")
const BruteScene: PackedScene = preload("res://scenes/enemies/brute.tscn")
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

var restantes: int = 0


func _ready() -> void:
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

    _armar_sala()


func _process(delta: float) -> void:
    if Input.is_key_pressed(KEY_R):
        _armar_sala()


func _armar_sala() -> void:
    for e in enemies.get_children():
        e.queue_free()
    restantes = enemy_spawns.get_child_count() + archer_spawns.get_child_count() \
        + brute_spawns.get_child_count()
    hud_enemy.text = "Enemigos: %d" % restantes
    for i in range(enemy_spawns.get_child_count()):
        _espawnear(SlimeScene, enemy_spawns.get_child(i))
    for i in range(archer_spawns.get_child_count()):
        _espawnear(ArcherScene, archer_spawns.get_child(i))
    for i in range(brute_spawns.get_child_count()):
        _espawnear(BruteScene, brute_spawns.get_child(i))


func _espawnear(escena: PackedScene, marker: Marker2D) -> void:
    var enemigo: CharacterBody2D = escena.instantiate()
    enemigo.global_position = marker.global_position
    enemigo.jugador = player
    enemigo.muerto.connect(_on_enemigo_muerto)
    enemies.add_child(enemigo)


func _on_enemigo_muerto(posicion: Vector2) -> void:
    restantes -= 1
    hud_enemy.text = "Enemigos: %d" % maxi(restantes, 0)
    if restantes <= 0:
        CombatFX.numero_dano("SALA DESPEJADA", player.global_position, Color(0.5, 1, 0.5))


func _on_player_hp(actual: int, maximo: int) -> void:
    hud_health.max_value = maximo
    hud_health.value = actual


func _on_player_murio() -> void:
    player.hide()
    CombatFX.numero_dano("HAS MUERTO", player.global_position, Color.WHITE)
    get_tree().create_timer(1.5).timeout.connect(_respawn_jugador)


func _respawn_jugador() -> void:
    player.global_position = player_spawn.global_position
    player.health.curar(player.health.maximo)
    player.estado = "idle"
    player.set_collision_layer(1)
    player.set_collision_mask(4)
    player.show()