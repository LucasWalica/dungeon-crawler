extends Area2D
## Cofre de la mazmorra (Fase 2, rediseño).
## Se abre con E estando cerca: da oro, a veces un objeto (rareza escalada por
## la profundidad de la sala) y fragmentos. Solo puede abrirse una vez.

const ItemDropScene: PackedScene = preload("res://scenes/effects/item_drop.tscn")
const HeartScene: PackedScene = preload("res://scenes/effects/heart.tscn")
const ItemFactoryScript: Script = preload("res://scripts/items/item_factory.gd")

var profundidad: int = 1
var abierto: bool = false
var _cerca: bool = false

@onready var visual: Polygon2D = $Visual
@onready var hint: Label = $Hint


func _ready() -> void:
    body_entered.connect(func(body: Node2D):
        if body.is_in_group("player"):
            _cerca = true
            hint.visible = not abierto)
    body_exited.connect(func(body: Node2D):
        if body.is_in_group("player"):
            _cerca = false
            hint.hide())


func _process(_delta: float) -> void:
    if _cerca and not abierto and Input.is_action_just_pressed("interact"):
        _abrir()


func _abrir() -> void:
    abierto = true
    _cerca = false
    hint.hide()
    visual.polygon = PackedVector2Array([
        Vector2(-16, 6), Vector2(16, 6), Vector2(12, 14), Vector2(-12, 14),
    ])
    visual.color = Color(0.45, 0.32, 0.18)
    AudioManager.play_sfx("loot")
    var oro: int = randi_range(15, 35 + 5 * profundidad)
    GameManager.anadir_loot(oro)
    CombatFX.numero_dano("+%d oro" % oro, global_position + Vector2(0, -16), Color(1, 0.8, 0.2))
    var r: float = randf()
    if r < 0.5:
        var drop: Area2D = ItemDropScene.instantiate()
        get_tree().current_scene.add_child(drop)
        drop.configurar(ItemFactoryScript.new().crear_aleatorio(_rareza()))
        drop.global_position = global_position + Vector2(-20, 0)
    elif r < 0.8:
        var frag: int = _fragmentos()
        GameManager.fragmentos += frag
        GameManager.fragmentos_cambio.emit(GameManager.fragmentos)
        CombatFX.numero_dano("+%d fragmentos" % frag, global_position + Vector2(0, -30), Color(0.6, 0.8, 1))
    var heart: Area2D = HeartScene.instantiate()
    get_tree().current_scene.add_child(heart)
    heart.global_position = global_position + Vector2(20, 0)


func _rareza() -> String:
    var r: float = randf()
    if profundidad >= 8 and r < 0.3:
        return "epico"
    return "raro" if r < 0.6 else "comun"


func _fragmentos() -> int:
    if profundidad >= 8 and randf() < 0.4:
        return 4
    return 2 if randf() < 0.5 else 1