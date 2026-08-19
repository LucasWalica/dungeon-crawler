extends Node2D
## Taberna (lobby) (Fase 3).
## Conecta con el backend vía WebSocket, gestiona la party (crear/unirse/dejar)
## y ofrece un tablón de mazmorras para iniciar la run de la party.

const ANCHO_MUNDO: float = 1600.0
const ALTO_MUNDO: float = 900.0

@onready var player: CharacterBody2D = $Player
@onready var player_spawn: Marker2D = $PlayerSpawn
@onready var party_panel: VBoxContainer = $UI/PartyPanel
@onready var party_title: Label = $UI/PartyPanel/PartyTitle
@onready var party_members: Label = $UI/PartyPanel/Members
@onready var name_input: LineEdit = $UI/NameInput
@onready var clase_label: Label = $UI/ClaseLabel
@onready var clase_panel: VBoxContainer = $UI/ClasePanel
@onready var join_input: LineEdit = $UI/PartyPanel/JoinInput
@onready var party_list: VBoxContainer = $UI/PartyPanel/PartyList
@onready var board_panel: Control = $UI/BoardPanel
@onready var board_title: Label = $UI/BoardPanel/Title
@onready var board_list: VBoxContainer = $UI/BoardPanel/List
@onready var status_label: Label = $UI/StatusLabel
@onready var hint_label: Label = $UI/HintLabel
@onready var board_trigger: Area2D = $BoardTrigger

var _cerca_tablon: bool = false
var _board_abierto: bool = false
var _party_id: String = ""


func _ready() -> void:
    var cam: Camera2D = $Player/Camera
    cam.limit_left = -int(ANCHO_MUNDO / 2)
    cam.limit_top = -int(ALTO_MUNDO / 2)
    cam.limit_right = int(ANCHO_MUNDO / 2)
    cam.limit_bottom = int(ALTO_MUNDO / 2)
    player.global_position = player_spawn.global_position

    # Red
    NetworkManager.nombre_local = name_input.text
    NetworkManager.conectar()
    NetworkManager.conectado.connect(_on_conectado)
    NetworkManager.error_servidor.connect(_on_error)
    NetworkManager.party_actualizada.connect(_on_party_actualizada)
    NetworkManager.parties_recibidas.connect(_on_parties_recibidas)
    NetworkManager.dungeons_recibidas.connect(_on_dungeons_recibidas)
    NetworkManager.dungeon_iniciada.connect(_on_dungeon_iniciada)
    NetworkManager.desconectado.connect(func():
        status_label.text = "Sin conexión con el servidor"
        _actualizar_botones())

    name_input.text_changed.connect(func(nuevo: String):
        NetworkManager.nombre_local = nuevo)

    _construir_clases()
    GameManager.clase_cambio.connect(_actualizar_clase_label)
    _actualizar_clase_label()

    board_trigger.body_entered.connect(func(body: Node2D):
        if body == player:
            _cerca_tablon = true
            hint_label.text = "Pulsa E para ver el tablón de mazmorras"
    )
    board_trigger.body_exited.connect(func(body: Node2D):
        if body == player:
            _cerca_tablon = false
            hint_label.text = "")

    $UI/PartyPanel/CrearButton.pressed.connect(NetworkManager.crear_party)
    $UI/PartyPanel/UnirseButton.pressed.connect(_unirse_por_input)
    $UI/PartyPanel/SalirButton.pressed.connect(NetworkManager.dejar_party)
    $UI/PartyPanel/RefreshButton.pressed.connect(NetworkManager.pedir_parties)
    $UI/BoardPanel/CloseButton.pressed.connect(_cerrar_tablon)

    if NetworkManager.esta_conectado():
        _on_conectado()


func _process(_delta: float) -> void:
    if Input.is_action_just_pressed("interact") and _cerca_tablon:
        _alternar_tablon()
    if Input.is_action_just_pressed("ui_cancel") and _board_abierto:
        _cerrar_tablon()


func _construir_clases() -> void:
    """Botonera de selección de clase (4 clases con stats y color distintos)."""
    for id in GameManager.CLASES:
        var info: Dictionary = GameManager.CLASES[id]
        var b := Button.new()
        b.text = "%s — %s" % [info.nombre, info.descripcion]
        b.custom_minimum_size = Vector2(290, 0)
        b.pressed.connect(GameManager.set_clase.bind(id))
        clase_panel.add_child(b)


func _actualizar_clase_label() -> void:
    clase_label.text = "Clase: %s" % GameManager.CLASES[GameManager.clase].nombre


func _on_conectado() -> void:
    status_label.text = "Conectado al servidor"
    NetworkManager.pedir_parties()
    NetworkManager.pedir_dungeons()
    _actualizar_botones()


func _on_error(mensaje: String) -> void:
    status_label.text = "Error: %s" % mensaje


func _on_party_actualizada(party_id: String, miembros: Array, lider: String) -> void:
    _party_id = party_id
    if party_id == "":
        party_title.text = "Party: ninguna"
        party_members.text = ""
        status_label.text = "Crea una party o únete a una existente"
    else:
        party_title.text = "Party: %s" % party_id
        var filas: Array[String] = []
        for m in miembros:
            var marca: String = " (líder)" if m.get("leader", false) else ""
            filas.append("- %s%s" % [m.get("name", "?"), marca])
        party_members.text = "\n".join(filas)
        status_label.text = "En party %s — el líder inicia la mazmorra desde el tablón" % party_id
    _actualizar_botones()


func _on_parties_recibidas(parties: Array, player_party: String) -> void:
    for hijo in party_list.get_children():
        hijo.queue_free()
    if parties.is_empty():
        var lbl := Label.new()
        lbl.text = "  (no hay parties abiertas)"
        lbl.modulate = Color(0.7, 0.7, 0.7)
        party_list.add_child(lbl)
        return
    for p in parties:
        var fila := HBoxContainer.new()
        var lbl := Label.new()
        lbl.text = "%s — %d/4" % [p.get("party_id", "?"), p.get("members", 0)]
        lbl.custom_minimum_size = Vector2(180, 0)
        var btn := Button.new()
        btn.text = "Unirse"
        btn.pressed.connect(NetworkManager.unirse_party.bind(p.get("party_id", "")))
        fila.add_child(lbl)
        fila.add_child(btn)
        party_list.add_child(fila)


func _on_dungeons_recibidas(dungeons: Array) -> void:
    for hijo in board_list.get_children():
        hijo.queue_free()
    for d in dungeons:
        var fila := HBoxContainer.new()
        var lbl := Label.new()
        lbl.text = "%s (%s, %d salas)" % [
            d.get("label", "Mazmorra"), d.get("biome_name", "?"), d.get("rooms", 0)]
        lbl.custom_minimum_size = Vector2(420, 0)
        var btn := Button.new()
        btn.text = "Iniciar"
        btn.pressed.connect(NetworkManager.iniciar_dungeon.bind(int(d.get("seed", 0))))
        fila.add_child(lbl)
        fila.add_child(btn)
        board_list.add_child(fila)


func _on_dungeon_iniciada(seed: int, biome: String, biome_nombre: String) -> void:
    status_label.text = "Entrando a la mazmorra (%s)..." % biome_nombre
    GameManager.iniciar_run(seed, biome)
    SceneManager.cambiar_a("res://scenes/run/room.tscn")


func _unirse_por_input() -> void:
    var codigo: String = join_input.text.strip_edges().to_upper()
    if codigo != "":
        NetworkManager.unirse_party(codigo)


func _alternar_tablon() -> void:
    if _board_abierto:
        _cerrar_tablon()
    else:
        _board_abierto = true
        board_panel.show()
        hint_label.text = "Pulsa E o Esc para cerrar"
        NetworkManager.pedir_dungeons()


func _cerrar_tablon() -> void:
    _board_abierto = false
    board_panel.hide()
    hint_label.text = "Pulsa E para ver el tablón de mazmorras" if _cerca_tablon else ""


func _actualizar_botones() -> void:
    var en_party: bool = NetworkManager.party_id_actual != ""
    $UI/PartyPanel/CrearButton.disabled = en_party
    $UI/PartyPanel/UnirseButton.disabled = en_party
    $UI/PartyPanel/SalirButton.disabled = not en_party
    for b in board_list.get_children():
        for c in b.get_children():
            if c is Button:
                c.disabled = not en_party