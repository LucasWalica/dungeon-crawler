# PLAN — Brotherhood of the Vault (MVP)

> Documento de trabajo del proyecto. Fechado: ago 2026.
> Fase actual: 0 — Cimientos.
> Lee también: [`ART-PIPELINE.md`](ART-PIPELINE.md) para el detalle de producción artística.

## 1. Concepto

Dungeon crawler de acción cooperativo (2-4 jugadores), top-down, combate en tiempo real.
Sensación Castlevania / Hades / Dead Cells en salas-arena top-down (decisión tomada para
reducir coste de animación y simplificar la generación procedural).

**MVP = bucle completo jugable de principio a fin** en 20-30 min por run, contenido reducido
pero pulido. Nada de scope creep.

## 2. Decisiones cerradas

| # | Decisión |
|---|---|
| 1 | Cliente: **Godot 4.6 + GDScript** (2D pixel-art, multiplayer integrado, export desktop trivial) |
| 2 | Netcode: **servidor autoritativo** = binario Godot headless. Corres como **listen server** para iterar rápido o como **dedicado en el VPS** (misma escena, cero duplicación) |
| 3 | Backend: **Django + DRF + PostgreSQL** en Docker (Oracle Free Tier ARM). Sin Celery. Sin Redis/Channels en el MVP (lobby por polling HTTP ~1.5s) |
| 4 | Party: **2-4 jugadores**, solo **código de invitación**. Matchmaking público descartado |
| 5 | Personajes: **1 esqueleto humanoide base personalizable** (mismo rig; variación por paleta/cabeza/arma/accesorios) |
| 6 | Cuenta: **varios personajes por cuenta** (slots) |
| 7 | Run: **de una sentada** (sin checkpoint; al morir/salir la run se pierde) |
| 8 | Estética: **Dark fantasy gótico, estilo Castlevania** |
| 9 | Nombre: **Brotherhood of the Vault** |
| 10 | Música: **generada con IA** (Suno/Udio; plan pago solo antes de publicar en Steam) |
| 11 | Anti-cheat: **validación en servidor autoritativo**, no prioritario en el MVP |
| 12 | Perks: **1 punto por nivel**, nodos raíz abiertos desde el inicio |
| 13 | Crafting reliquia: **versión mínima** (fragmento → objeto fijo por clase) |
| 14 | Salas por run: **12-16** (60% combate / 25% evento / 15% tienda), **escalado de duración por profundidad** (mayor profundidad = salas épicas más largas) |
| 15 | Presupuesto arte: **todo gratis** (free tiers IA + LibreSprite + packs CC0) |
| 16 | Destino: **Steam/Windows a futuro**, pruebas con amigos primero |
| 17 | **Multi-bioma procedural**: las salas de una run combinan biomas (hielo, selvático, ruinas abandonadas, castillo). Se reutiliza la geometría de la sala cambiando estética (tileset + paleta + props + enemigos). MVP: **4 biomas × 1 boss** |

## 3. Stack

| Capa | Decisión |
|---|---|
| Cliente | Godot 4.6 + GDScript |
| Netcode | ENet/UDP, high-level multiplayer (RPC + MultiplayerSpawner/Synchronizer) |
| Servidor de juego | Godot headless (dedicated server export) — VPS o listen server local |
| Backend | Django + DRF + PostgreSQL (Docker) en Oracle Free Tier ARM |
| Ops | Sin Celery; lobby por polling HTTP; Redis/Channels solo si duele |

**El combate tick a tick NO va en Django.** Django gestiona: auth, personajes/progreso,
catálogo de items, seeds, salas/códigos, resultados de run. El binario Godot headless genera
la mazmorra (RNG determinista) y resuelve el combate de forma autoritativa.

## 4. Arquitectura de red

```
Jugador ──HTTP auth/crear sala──▶ Django (persistencia, catálogo, códigos, resultados)
   │                                   │
   │  ENet UDP (combate, autoritativo)  │  Django lanza instancia Godot headless
   ▼                                   ▼
   └──────────▶ Godot Server (VPS o listen) ◀── seed + party config
                        │ genera mazmorra (RNG determinista, la envía a clientes)
                        │ daño / AI / drops autoritativos
                        │ reporta resultado de run a Django (HTTP)
```

- **Viabilidad en tu VPS**: una run 2-4 jugadores ≈ 300-500MB RAM y <1 core en Godot
  headless. Con 2 cores/12GB caben Django + Postgres + 1-2 runs simultáneas.
- Jugador local: prediction ligera. Resto: interpolación.
- Desconexión: el dedicado mantiene la run y permite reconexión (misma IP/puerto).
  En listen server, si se va el host → extracción temprana (aceptable en MVP).
- **Tarea ops**: abrir el puerto UDP en ingress rules de Oracle + firewall del SO.

## 5. Core loop de una run

1. Entrar a la mazmorra procedural (solo o en party).
2. Encontrar **reliquias/boons temporales** (solo válidos para la run, estilo Hades).
3. Grafo de salas con orden garantizado: inicio → intermedias (combate/evento/tienda) → boss.
   Siempre existe camino garantizado al boss.
4. Loot en "mochila" limitada durante la run (drop instanciado por jugador).
5. Al salir (extracción): elegir **3 objetos** para llevarlos de forma permanente. El resto se pierde.
6. Equipar (arma + parte de armadura) de forma persistente.
7. XP entre runs: nivel + puntos de perk. Sin reset de personaje.
8. Dificultad parametrizada por nivel medio de party y tamaño (spawns/tier/modificadores).

### Reliquia de clase
- Slot de reliquia que solo se encuentra/equipa durante la run (boon de Hades).
- No se extrae directamente; el boss dropea un **fragmento**.
- En el hub entre runs: canje **fragmento → objeto fijo por clase** (versión permanente más débil).

## 6. Generación procedural de mazmorras

- Grafo de nodos: inicio → N intermedias → boss (RNG determinista en el servidor).
- **Implementación actual (2026-08-19)**: mazmorra **persistente e interconectada** en una
  única escena sobre cuadrícula 5×5 (`RunGenerator`, `ROOM_SIZE=900`). Puertas abiertas
  entre salas vecinas (sin bloqueo por combate), **exploración con niebla**, **cofres**
  (E), **minimapa**, salas por tipo (inicio/combate/élite/tienda/tesoro/evento/jefe),
  jefe en la sala más lejana (BFS). Al matar al jefe → "RUN COMPLETA" pero se puede
  seguir explorando. R reinicia la run.
- **Multi-bioma**: cada sala de la run se asigna a un bioma (hielo, selvático, ruinas
  abandonadas, castillo) de forma procedural con el seed. La dificultad la marca la
  **profundidad** de la sala (posición en el grafo), no el bioma.
- **Reuso de salas**: las plantillas son geometría biome-agnóstica (mismo layout, spawns
  y puertas); el bioma se aplica al instanciar: tileset + paleta + props + set de enemigos.
  Cambiar la estética = nuevo bioma, no nueva sala.
- Plantillas reutilizables (objetivo 30-50 para el MVP), con variaciones de spawn.
  Layouts: IA genera concepto + tileset; el gameplay (spawns/puertas/colisiones) se monta en Godot.
- Dificultad adaptativa: parametrizar spawns según nivel medio de party y tamaño,
  no rediseñar salas.
- MVP: **4 biomas × 1 boss** (4 bosses en total).

## 7. Clases (4 en el MVP)

| Clase | Recurso | Arma base | Tank | DPS melee | DPS ranged | Soporte/control |
|---|---|---|---|---|---|---|
| Guerrero | Furia | Espada+escudo / 2 manos | Sí (base) | Sí (perk) | — | — |
| Pícaro | Combo/energía | Arco / dagas gemelas | — | Sí (perk) | Sí (base) | Sí (perk, trampas) |
| Clérigo | Maná | Bastón/tomo | — | — | Sí (perk) | Sí (base) |
| Druida | Carga elemental | Garras/foco | Parcial (shapeshift) | Sí (perk) | Sí (perk) | Sí (base, terreno) |

- Árbol compacto de **15-18 nodos por clase**, 3 sub-ramas + nodos puente centrales.
- Desbloqueo: **1 punto por nivel**, raíces abiertas desde el inicio.

## 8. Itemización

- **Bases + prefijos + sufijos** (patrón Diablo/PoE) diseñado a mano. IA solo para el icono.
- Rareza (común/raro/épico/legendario) ponderada por nivel de mazmorra. Drop bajo en niveles altos.
- Los objetos pueden dar una habilidad opcional al equiparlos.
- Rarity visual: borde de color + tintado por shader en Godot (no arte por rareza).

## 9. Fases con Definition of Done

### Fase 0 — Cimientos (~1 semana)
- Repo git, esqueleto Godot (carpetas, autoloads), CI opcional.
- Django+DRF skeleton + Postgres en Docker + `/health`, deploy a Oracle.
- Estándares de arte v0 (ver ART-PIPELINE.md §1).
- **DoD**: Godot abre y corre una escena vacía; Django responde en el VPS.

### Fase 1 — Prototipo de combate (~2-3 semanas) — LA fase más importante
- 1 clase (Guerrero), 1 enemigo (slime), 1 sala. Placeholders Kenney + cuadros de color.
- Move 8-dir, dash con i-frames, ataque melee (hitbox + knockback), AI chase/attack,
  hit-stop, screenshake, daño flotante, muerte/respawn rápido.
- Cámara + límites de arena.
- **Estado 2026-08-19**: prototipo de combate completo y jugable. Enemigos con sistema de
  visión (radio+cono+LOS, patrulla, aggro, memoria, leash): slime (melee), arquero (rango con
  telegrafo) y bruto (tanque con embestida). Jugador: 8-dir, dash con i-frames, combo de 3
  golpes, skill de giro (attack2), contador de combo. Arena con pilares de cobertura, HUD,
  oro con imán, corazones y SFX placeholder. Falta el playtest del amigo (DoD).
- **DoD**: un amigo juega 5 min y dice "esto tiene potencial". Si no, se itera aquí SIN avanzar.

### Fase 2 — Bucle de progresión single-player (~4 semanas)
- **Estado 2026-08-19**: Fase 2 core completa (run procedural con seed/bioma, XP/nivel/perks,
  itemización con 7 slots de equipo). Fase 3 arrancada: backend Django con Channels (WebSocket
  en `/ws/lobby/`, parties en memoria, tablón de mazmorras, inicio broadcast a la party),
  `NetworkManager` con WebSocket real, escena de taberna (party + tablón), 3 biomas
  (cripta/bosque/abismo) con paleta, 4 clases jugables (guerrero/ladrón/mago/clérigo con stats
  y color) y 3 bosses por bioma (lich/treant/forjador con fase 2 e invocación). Sistema de
  perks ampliado (11 perks, afinidad por clase al subir de nivel), bosses con habilidades y
  auto-buffs (furía, nova, regeneración, guardián, armadura fundida, lluvia de lava) y
  paneles de estado del personaje (Tab) y del rival objetivo (auto-apuntado). Mapa
  rediseñado a mazmorra interconectada persistente (exploración con niebla, cofres,
  minimapa, pasajes abiertos, jefe = run completa sin fin de run). Resolución fijada a
  1920×1080 (HUD y paneles de mazmorra/taberna/menú reescalados). Cobertura de tests
  headless: 12 escenas de test (generación 5×5, boss, patrones, perks, UI de sala, combate
  melee/giro, exploración, respawn, inventario/pausa, dash/i-frames, resolución, flujo con
  servidor). Bugs corregidos: golpe letal ya no vuelve al estado "dolor" (respawn correcto),
  Esc cierra inventario/modal con el árbol pausado, tween de muerte ignora la pausa del
  modal de perks (las salas se limpian siempre), cofres sin doble cálculo de fragmentos.
  Login pendiente (se testea sin él).
- Generador procedural de grafo con seed: 12-16 salas, boss final garantizado, 1-2 miniboss,
  ratio 60/25/15, escalado por nivel de bioma.
- Itemización bases+prefijos+sufijos, rarezas, drop instanciado, mochila limitada,
  extraer 3, equipar, persistencia.
- 4 clases: recursos (Furia/Combo/Maná/Carga) + kit base (básico + 1-2 skills).
- Árbol de perks (15-18 nodos), 1 punto por nivel, raíces abiertas.
- Reliquias de run + crafting mínimo (fragmento → objeto fijo por clase).
- XP/nivel, resumen de run, HUD. Primeros 2 bosses (uno por bioma de los 2 primeros biomas).
- **DoD**: run single-player completa de principio a fin con progreso persistente.

### Fase 3 — Coop online (~3-4 semanas)
- Arquitectura server-authoritative (escena servidor común). Listen server primero, luego headless VPS.
- Lobby con código (Django), 2-4 jugadores, cada uno con su cuenta y personaje.
- Sync: inputs RPC, daño/AI/drops en servidor, interpolación, MultiplayerSpawner/Synchronizer.
- Desconexión/reconexión; host migration mínima.
- **DoD**: 4 amigos juegan una run cooperativa completa sin desync grave.

### Fase 4 — Producción de assets + contenido (~4-5 semanas, en paralelo a F2-F3)
- Pipeline completo IA→limpieza→Godot (detalle en ART-PIPELINE.md).
- Completar los **4 biomas** (tilesets, paletas, props, sets de enemigos) + 2 bosses
  restantes (total 4, uno por bioma).
- Icons de items, UI, retratos, logo. Audio (música IA + SFX).
- **DoD**: el juego tiene identidad visual y sonora coherente.

### Fase 5 — Pulido y lanzamiento (~2 semanas)
- Balance, dificultad, bugs, rendimiento en VPS, export Windows, playtest con amigos, prep Steam.
- **DoD**: build instalable jugado por 4 personas sin bugs críticos.

**Estimación total: ~13-17 semanas** a ritmo constante.

## 10. Desglose técnico por sistema

### Backend (Django+DRF)
- Auth (registro/login token), perfiles de jugador.
- Modelos: Character (clase, nivel, XP, puntos, equipo), item catalog (bases/prefijos/sufijos/
  recetas), RunSession (seed, party, estado), Lobby (código, members, estado).
- Endpoints: crear/unirse/abandonar sala, iniciar run (genera seed + configuración por party),
  reportar resultado de extracción (persiste loot/XP), canje fragmento→objeto.
- Migraciones + Docker Compose + deploy Oracle + backups de Postgres.

### Cliente Godot — Combate
- CharacterController top-down 8-dir, dash, hitboxes melee, proyectiles, knockback, hit-stun,
  i-frames, pipeline de daño (fuente→target→números→estado), status effects.
- Enemy AI: state machine (idle/chase/attack/hurt/death), melee+ranged, elites con modificadores.
- Boss AI: fases scripteadas para los 4 bosses.

### Cliente Godot — Dungeon procedural
- Generador de grafo con RNG determinista (seed): genera la run y **asigna bioma a cada
  sala**; plantillas de sala biome-agnósticas (TileMap scenes + nodos spawn, tileset por
  bioma en runtime), puertas entre salas, sala tienda/evento, boss gate.
- Dificultad parametrizada (nº enemigos/tier/modificadores según nivel medio y tamaño de party).

### Cliente Godot — Items/Progresión
- Generación de items (base+prefijo+sufijo+rareza con RNG seed), drop instanciado,
  mochila limitada, UI de extracción (elegir 3), equipar (arma+armadura), tooltips, rarezas.
- XP/level/points, UI árbol de perks, reliquias de run, hub entre runs + crafting mínimo.

### Networking (Godot)
- NetworkManager (ENet), autenticación contra Django, escena servidor común
  (detectar `OS.has_feature("dedicated_server")` / `--headless`), RPC de inputs,
  interpolación de entidades remotas, spawner/sync de entidades,
  desconexión/reconexión, reporte de resultados a Django.

### UI
- Menú principal, selección de clase, hub (loadout/perks/crafting), lobby con código,
  HUD (vida/recurso/cooldowns/loot), resumen de run.

## 11. Salas de mazmorra con IA

La IA genera **concepto + tileset**; el gameplay lo montas en Godot:
1. Layout concepto: **SpriteFlow** (preset Dungeon + Pixel 16-bit, top-down, gótico).
2. Tileset autotile 16x16 **por bioma**: **PixelLab / SpriteAI** → limpieza LibreSprite →
   Godot TileMap autotile. La geometría de la sala se reutiliza; solo cambia el tileset.
3. Montaje en Godot: cada plantilla = escena con TileMap (tileset por bioma en runtime) +
   `SpawnPoint` / `Door` / `Cover` / `EventMarker` / `ShopNPC`. El grafo y la asignación
   de bioma por sala se generan en código.
4. Alternativa para pintar mapas: **Gamelabs AI Map Editor** (export JSON/PNG/tileset atlas).

## 12. Pipeline de assets (resumen)

Detalle completo en [`ART-PIPELINE.md`](ART-PIPELINE.md). Resumen:
- **Generación IA**: PixelLab (rotaciones/tilesets/consistencia), SpriteAI (tamaño exacto/animación),
  Retro Diffusion (frames clave), Pixie.haus (pruebas).
- **Editor manual gratis**: LibreSprite (fork de Aseprite) + Piskel.
- **Packs CC0 para arrancar**: Kenney, OpenGameArt, itch.io (Pixel Frog, Ansimuz, 0x72).
- **Icons**: game-icons.net (CC BY 3.0) o generados. Rarity = tint shader, no arte.
- **Música IA**: Suno/Udio (ver licencias §14). **SFX**: ElevenLabs (pago) o CC0 (Kenney/Sonniss).
- Estándares: 32x32 chars, tiles 16x16, icons 32x32, paleta por bioma (.gpl), 4 direcciones,
  naming `entidad_estado_direccion_frame`, filtro `nearest` + pixel snap.

## 13. Decisiones abiertas (no bloquean desarrollo)

- **Naming**: clases y bosses (el título ya es *Brotherhood of the Vault*).
- **Paletas exactas de los 4 biomas** (resolver con el moodboard, Fase 1).
- **Cuándo activar plan pago** de Suno/SpriteAI de cara a Steam.
- **¿Múltiples runes simultáneas en el VPS?** (capacidad, decidir al desplegar dedicado).

## 14. Licencias y riesgos

- Mantener `LICENSE.md` con la fuente de cada asset (crítico para Steam).
- CC0 = seguro. **Free tiers de IA: verificar términos comerciales antes de publicar.**
- Música IA: free tier = sin derechos comerciales; litigio activo Sony/UMG →
  usar plan pago (~$10/mes) antes del lanzamiento o sustituir por CC0.
- Riesgo principal de la IA: inconsistencia de estilo → mitigado con paleta fija +
  style suffix + limpieza en LibreSprite.
