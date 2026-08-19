"""Consumer del lobby (WebSocket).

Gestiona las parties y el tablón de mazmorras.

Protocolo (JSON):

Cliente → Servidor:
  {"type": "party.create", "name": "Lucas"}
  {"type": "party.join", "party_id": "ABC12", "name": "Lucas"}
  {"type": "party.leave"}
  {"type": "parties.list"}
  {"type": "dungeons.list"}
  {"type": "dungeon.start", "seed": 12345}

Servidor → Cliente:
  {"type": "welcome", "player_id": "...", "name": "..."}
  {"type": "party.updated", "party_id": "...", "members": [{"name", "leader"}], "leader": "..."}
  {"type": "parties.list", "parties": [{"party_id", "leader", "members"}], "player_party": "..."}
  {"type": "dungeons.list", "dungeons": [{"seed", "biome", "biome_name", "rooms", "label"}]}
  {"type": "dungeon.started", "seed", "biome", "biome_name"}
  {"type": "error", "message"}

Sin autenticación por ahora (login pendiente): el cliente se identifica con un
nombre libre elegido en la taberna.
"""

import random
import string

from channels.generic.websocket import AsyncWebsocketConsumer

MAX_PARTY = 4
BIOMES = [
    {"id": "cripta", "nombre": "Cripta"},
    {"id": "bosque", "nombre": "Bosque sombrío"},
    {"id": "abismo", "nombre": "Abismo de fuego"},
]

# Registro en memoria de parties y jugadores. Cada entrada de party:
#   party_id -> {"leader": channel, "members": {channel: name}, "started": bool}
PARTIES = {}
# channel -> party_id
PLAYER_PARTY = {}

# Lista de mazmorras ofertadas en el tablón (fija por proceso).
_rng = random.Random()
DUNGEONS = []
for _i in range(6):
    _seed = _rng.randint(1, 999999)
    _biome = _rng.choice(BIOMES)
    DUNGEONS.append(
        {
            "seed": _seed,
            "biome": _biome["id"],
            "biome_name": _biome["nombre"],
            "rooms": 14,
            "label": "Mazmorra de la %s" % _biome["nombre"],
        }
    )


def _codigo_party() -> str:
    """Genera un código de party único de 5 caracteres."""
    alfabeto = string.ascii_uppercase + string.digits
    while True:
        codigo = "".join(_rng.choice(alfabeto) for _ in range(5))
        if codigo not in PARTIES:
            return codigo


class LobbyConsumer(AsyncWebsocketConsumer):
    """Conexión WebSocket de un jugador en el lobby (taberna)."""

    async def connect(self):
        await self.accept()
        self.party_id = None
        self.nombre = ""

    async def disconnect(self, close_code):
        await self._salir_de_party()
        await self.channel_layer.group_discard("lobby", self.channel_name)

    async def receive(self, text_data=None, bytes_data=None):
        try:
            import json

            mensaje = json.loads(text_data)
        except Exception:
            await self._enviar_error("Mensaje JSON inválido")
            return
        tipo = mensaje.get("type", "")
        if tipo == "party.create":
            await self._crear_party(mensaje.get("name", "Jugador"))
        elif tipo == "party.join":
            await self._unirse_party(mensaje.get("party_id", ""), mensaje.get("name", "Jugador"))
        elif tipo == "party.leave":
            await self._salir_de_party()
        elif tipo == "parties.list":
            await self._listar_parties()
        elif tipo == "dungeons.list":
            await self._listar_dungeons()
        elif tipo == "dungeon.start":
            await self._iniciar_dungeon(mensaje.get("seed"))
        else:
            await self._enviar_error("Tipo de mensaje desconocido: %s" % tipo)

    # --- Party -----------------------------------------------------------------

    async def _crear_party(self, nombre: str):
        if self.party_id:
            await self._enviar_error("Ya estás en una party")
            return
        codigo = _codigo_party()
        self.party_id = codigo
        self.nombre = nombre
        PARTIES[codigo] = {"leader": self.channel_name, "members": {}, "started": False}
        PARTIES[codigo]["members"][self.channel_name] = nombre
        PLAYER_PARTY[self.channel_name] = codigo
        await self.channel_layer.group_add(codigo, self.channel_name)
        await self.send_json({"type": "welcome", "player_id": self.channel_name, "name": nombre})
        await self._broadcast_party_state()

    async def _unirse_party(self, codigo: str, nombre: str):
        if self.party_id:
            await self._enviar_error("Ya estás en una party")
            return
        codigo = codigo.upper().strip()
        party = PARTIES.get(codigo)
        if not party:
            await self._enviar_error("No existe esa party")
            return
        if party["started"]:
            await self._enviar_error("Esa party ya está dentro de una mazmorra")
            return
        if len(party["members"]) >= MAX_PARTY:
            await self._enviar_error("Party llena (máximo %d)" % MAX_PARTY)
            return
        self.party_id = codigo
        self.nombre = nombre
        party["members"][self.channel_name] = nombre
        PLAYER_PARTY[self.channel_name] = codigo
        await self.channel_layer.group_add(codigo, self.channel_name)
        await self.send_json({"type": "welcome", "player_id": self.channel_name, "name": nombre})
        await self._broadcast_party_state()

    async def _salir_de_party(self):
        if not self.party_id:
            return
        codigo = self.party_id
        party = PARTIES.get(codigo)
        if party:
            party["members"].pop(self.channel_name, None)
            if not party["members"]:
                del PARTIES[codigo]
            elif party["leader"] == self.channel_name:
                # El líder se fue: pasa a ser el primer miembro restante.
                party["leader"] = next(iter(party["members"]))
        await self.channel_layer.group_discard(codigo, self.channel_name)
        PLAYER_PARTY.pop(self.channel_name, None)
        self.party_id = None
        # Notificamos a los que quedan en la party.
        if PARTIES.get(codigo):
            await self._broadcast_party_state(codigo)

    async def _listar_parties(self):
        lista = []
        for codigo, party in PARTIES.items():
            if not party["started"] and len(party["members"]) < MAX_PARTY:
                lista.append(
                    {
                        "party_id": codigo,
                        "leader": party["members"][party["leader"]],
                        "members": len(party["members"]),
                    }
                )
        await self.send_json({"type": "parties.list", "parties": lista, "player_party": self.party_id or ""})

    async def _broadcast_party_state(self, codigo=None):
        codigo = codigo or self.party_id
        if not codigo:
            return
        party = PARTIES.get(codigo)
        if not party:
            return
        miembros = [
            {"name": name, "leader": channel == party["leader"]}
            for channel, name in party["members"].items()
        ]
        await self.channel_layer.group_send(
            codigo,
            {
                "type": "party.updated",
                "party_id": codigo,
                "members": miembros,
                "leader": party["members"].get(party["leader"], ""),
            },
        )

    # --- Mazmorras -------------------------------------------------------------

    async def _listar_dungeons(self):
        await self.send_json({"type": "dungeons.list", "dungeons": DUNGEONS})

    async def _iniciar_dungeon(self, seed=None):
        if not self.party_id:
            await self._enviar_error("Necesitas una party para iniciar una mazmorra")
            return
        party = PARTIES.get(self.party_id)
        if not party:
            return
        if party["leader"] != self.channel_name:
            await self._enviar_error("Solo el líder de la party puede iniciar la mazmorra")
            return
        if party["started"]:
            await self._enviar_error("La party ya está dentro de una mazmorra")
            return
        dun = None
        if seed is not None:
            for d in DUNGEONS:
                if d["seed"] == int(seed):
                    dun = d
                    break
        if not dun:
            dun = {
                "seed": _rng.randint(1, 999999),
                "biome": _rng.choice(BIOMES)["id"],
                "biome_name": _rng.choice(BIOMES)["nombre"],
                "rooms": 14,
            }
        party["started"] = True
        await self.channel_layer.group_send(
            self.party_id,
            {
                "type": "dungeon.started",
                "seed": dun["seed"],
                "biome": dun["biome"],
                "biome_name": dun["biome_name"],
            },
        )

    # --- Utilidades ------------------------------------------------------------

    async def send_json(self, contenido: dict):
        import json

        await self.send(text_data=json.dumps(contenido, ensure_ascii=False))

    async def _enviar_error(self, mensaje: str):
        await self.send_json({"type": "error", "message": mensaje})

    # Handlers de eventos de grupo (invocados por group_send) -------------------

    async def party_updated(self, event):
        await self.send_json(event)

    async def dungeon_started(self, event):
        await self.send_json(event)