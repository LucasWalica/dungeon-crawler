# ART-PIPELINE — Pipeline de creación artística

> Documento de trabajo del proyecto. Fechado: ago 2026.
> Complemento de [`PLAN.md`](PLAN.md). Define CÓMO se produce todo el arte del MVP.
> Identidad: **Dark fantasy gótico, estilo Castlevania**. Presupuesto: **todo gratis**.

## 1. Estándares globales (se fijan el día 1, no se negocian)

| Regla | Valor |
|---|---|
| Grid personajes/enemigos | 32x32 |
| Grid bosses | 64x64 |
| Grid tiles | 16x16 (autotile) |
| Grid icons | 32x32 |
| Direcciones | 4 (abajo/arriba/izquierda/derecha). Una horizontal se espeja → ahorro 50% de frames. Nada de 8 dirs en el MVP |
| Paleta | 24-32 colores por bioma, exportada a `.gpl` |
| Naming | `entidad_estado_direccion_frame.png` → `warrior_walk_down_0.png` |
| Godot import | filtro `nearest`, pixel snap ON, `SpriteFrames`/slicing, texturas sin comprimir |
| Licencias | registro por asset en `LICENSE.md` |

**Regla de oro**: todo output de IA se remapea SIEMPRE a la paleta del bioma en LibreSprite.
Es la única forma de evitar que cada sprite parezca de un juego distinto.

## 2. Identidad visual: Dark Fantasy Gótico (Castlevania)

1. **Moodboard primero**: 10-15 imágenes de referencia (arquitectura gótica, calabozos,
   luz de antorchas, paletas frías).
2. Extraer de ahí el **style suffix** — bloque de texto que se añade a TODOS los prompts.

Style suffix recomendado:

> `16-bit gothic dark fantasy pixel art, Castlevania-inspired, top-down view, limited palette (dark blues, purples, stone grays, warm torch orange highlights), strong rim lighting from above, thick dark outlines, atmospheric fog, no text, no watermark, 32x32 grid`

**Reglas de luz/color**:
- Exteriores de sala: fríos (azul/púrpura/piedra gris).
- Focos de antorcha: cálidos (naranja) — añaden contraste y guían al jugador.
- Personajes con contorno oscuro grueso → legibilidad en combate.

**Identidad por bioma** (aplica a tileset, props y enemigos de cada bioma):
- **Hielo**: paleta azul-blanco-cian, nieve, carámbanos, cristales; luz fría total.
- **Selvático**: verdes profundos, musgo, raíces, hojas; luz moteada cálida.
- **Ruinas abandonadas**: grises pétreos, ocres, hierba seca; luz fría con polvo.
- **Castillo**: piedra gótica, púrpura/azul noche, antorchas; focos cálidos de antorcha.
- Todos comparten el style suffix base (16-bit, gótico, top-down, atmósfera).

## 3. Pipeline de personajes (skeleton único personalizable)

**Filosofía**: NO se generan 4 personajes completos. Se genera **una base humanoide** y se
varía por capas (paleta, cabeza/peinado, arma, accesorios). Ahorro ~70% del arte.

1. **Concepto base** (SpriteAI, 32x32 exacto): "knight humanoid, idle pose, front view" + style suffix.
2. **Rotación 4 direcciones** (PixelLab, concept-to-rotation): genera down/up/left/right consistentes.
3. **Animación** (SpriteAI animator o PixelEngine): idle, walk, attack1, dash, hurt, death.
   Por dirección, o manual en LibreSprite a partir de 1-2 frames clave.
4. **Limpieza** en LibreSprite: remapear a paleta, limpiar píxeles sueltos, unificar contornos.
5. **Reskins de clase**: mismas animaciones; se cambia paleta + cabeza/peinado + arma superpuesta.
   4 clases = 1 base + 4 skins + 4 armas.
6. Import en Godot como `SpriteFrames`. **El arma va como nodo separado** para que el
   equipamiento se refleje en el sprite.

**Personalización**: el sistema de capas (cabeza, cuerpo, arma) se prepara en Godot desde el
inicio → permite variaciones futuras y reflejar el equipo equipado.

## 4. Pipeline de enemigos y bosses (multi-bioma)

- **Siluetas base reutilizables** (mismo proceso que personajes: concepto → rotación →
  anims idle/walk/attack/hurt/death): slime, melee, ranged/arquero, brute grande,
  elite (variante color+escala+modificadores), miniboss.
- **Reskin por bioma**: cada bioma recibe las siluetas base remapeadas a su paleta
  (hielo → esqueletos escarchados, selvático → criaturas musgosas, ruinas → espectros,
  castillo → armaduras poseídas) + **1-2 enemigos únicos por bioma** para identidad.
- **4 bosses (1 por bioma)**: 64x64, más frames y **animaciones por fase**
  (telegrafía → golpe → recovery). Crítico para gameplay legible.

## 5. Pipeline de escenarios y salas (multi-bioma)

La IA genera **concepto + tileset**; el gameplay se monta en Godot (spawns, puertas,
colisiones, walkability). Generar "la sala terminada" con IA produce imágenes bonitas sin
datos de juego útiles.

- **Plantillas biome-agnósticas**: la geometría de la sala (layout, puertas, spawns,
  colisiones) es única y se reutiliza en todos los biomas. El bioma solo cambia
  tileset + paleta + props + enemigos → máxima reutilización.
1. **Tileset autotile 16x16 POR BIOMA** (PixelLab o SpriteAI): suelo (3-4 variantes),
   paredes (4 lados + esquinas), puertas, transiciones. Limpieza → Godot TileMap autotile.
   4 tilesets para el MVP (uno por bioma).
2. **Layouts de sala**: SpriteFlow (preset Dungeon + Pixel 16-bit, top-down) para conceptos
   "gothic room con X salidas, con cobertura/arena/tesoro". Referencia de diseño.
3. **Montaje en Godot**: cada plantilla = escena con TileMap (referencia al tileset por
   bioma en runtime) + nodos `SpawnPoint(enemies)`, `Door`, `Cover`, `EventMarker`,
   `ShopNPC`. El grafo y la asignación de bioma por sala se generan en código (RNG servidor).
4. **Props por bioma**: antorchas, carámbanos, raíces, pilares rotos, cofres —
   batch de sprites sueltos por bioma.
5. **Sala tienda/evento**: misma mecánica, contenido scripteado (hub entre runs).
6. Alternativa para pintar mapas visualmente: **Gamelabs AI Map Editor** (export JSON/PNG/tileset atlas).

## 6. Pipeline de VFX

Regla: **primero partículas de Godot** (CPUParticles2D — gratis, sin arte, perf correcta).
IA solo para sprites VFX: proyectiles, explosiones 2-4 frames, runas de teletransporte.
Daño/hit (sparks, dash dust, números flotantes) = partículas + shader, no arte.

## 7. Pipeline de items e icons

- **1 icon por base** (~30 bases de arma/armadura) a 32x32 (SpriteAI/PixelLab).
- **Rareza = NO arte extra**: borde de color + tintado por shader en Godot
  (común gris / raro azul / épico morado / legendario dorado). Ahorra 4x.
- Iconos pequeños (poción/reliquia): game-icons.net (CC BY 3.0, atribución) o generados en batch.
- **Los stats/balance se diseñan a mano. La IA nunca genera datos de items.**

## 8. Pipeline de UI

HUD (vida/recurso/cooldowns), botones, paneles, retratos de clase, logo, fondo de hub.
1-2 sesiones de PixelLab/SpriteAI con el style suffix → limpieza rápida → nueve-slices de Godot.
**La UI se refina la última** (se itera sobre placeholders durante el dev).

## 9. Pipeline de audio (música IA + SFX)

### Música (IA)
- **Suno v5** (o Udio): tracks para el MVP → menú, **1 tema por bioma (4)**,
  boss, hub/tienda. Los temas de bioma se pueden variar con stems (intensidad baja/alta).
- Prompts instrumentales específicos:
  > `dark gothic dungeon ambient loop, 90 BPM, harpsichord, organ, sparse cello, no drums, tense`
- **Workflow**:
  1. Generar 5-10 takes.
  2. Elegir el que encaja en la mezcla (no el que suena mejor solo).
  3. Exportar stems si el plan lo permite.
  4. **Cortar loop limpio + crossfade en el DAW** (los loops no cierran solos).
  5. **Bajar a -18/-14 LUFS** (la IA masteriza a ~-8, demasiado caliente).
  6. Mezclar contra SFX en el build, no en el DAW solo.

### SFX
- **ElevenLabs Sound Effects** (líder, pago) para hits de espada, rugidos, magia.
- **Gratis/CC0**: Kenney Audio, Sonniss GDC packs, OpenGameArt (filtro CC0) →
  pasos, UI, hits, drops, puertas. ~40 clips.
- Regla: **3-4 variantes por sonido repetitivo** (evita el loop cansino).

### Licencias de audio (crítico)
- Free tier de Suno/Udio = **sin derechos comerciales**. Antes de publicar en Steam →
  plan pago (~$10/mes) o packs CC0. Verificar términos vigentes (litigio activo Sony/UMG).
- Para MVP privado entre amigos no hay problema.

## 10. Orden de producción (cuándo se genera cada cosa)

1. **Fase 1**: solo placeholders Kenney + cuadros de color (cero IA). Validar el combate.
2. **Fase 2**: 2 biomas (tilesets + props) → personaje base (4 dirs, 6 anims) → 4 reskins →
   siluetas base de enemigos → bosses 1-2. VFX con partículas.
3. **Fase 3**: (sin arte nuevo, se reutiliza todo) — networking.
4. **Fase 4**: 2 biomas restantes (reskin paleta + props + enemigos únicos) + bosses 3-4,
   icons de items, UI final, música (Suno), SFX.
5. **Fase 5**: pulido visual, retratos, logo, Steam capsules si se va a Steam.

## 11. Tabla de assets MVP (totales)

| Categoría | Cantidad |
|---|---|
| Personajes (1 base × 4 skins) | 4 × (4 dirs × 6 anims) |
| Siluetas base de enemigos | 6 + elite + miniboss (reskin ×4 biomas + 1-2 únicos/bioma) |
| Bosses | 4 (1 por bioma) |
| Tilesets autotile | 4 biomas × (~20 tiles + ~10 props) |
| Icons de items | ~30 bases (+ tint rareza por shader) |
| VFX | ~15 (mayoría partículas Godot) |
| UI | ~20 elementos |
| Música | 6-7 tracks IA (menú, 4 biomas, boss, hub) |
| SFX | ~40 clips |

## 12. Herramientas (referencia rápida)

| Rol | Herramienta | Coste | Notas |
|---|---|---|---|
| Generación IA principal | PixelLab (pixellab.ai) | Free tier | Rotaciones 4/8 dirs, tilesets, inpainting, consistencia de estilo |
| Generación IA alt / animación | SpriteAI (sprite-ai.art) | Free tier ~25 gens | Tamaño de sprite exacto (32-512px), animación por prompt, plugin Aseprite/LibreSprite |
| Frames clave de bosses | Retro Diffusion | Pago por imagen | Solo un puñado de frames si se quiere calidad sin suscripción |
| Pruebas rápidas | Pixie.haus | Free tier | Sin control de tamaño; solo conceptos |
| Editor manual | LibreSprite + Piskel | Gratis | Import paletas .gpl, onion skinning, export spritesheet |
| SD local (opcional) | Stable Diffusion + modelo Pixel Art (HuggingFace) | Gratis (requiere GPU) | Generación ilimitada con licencia libre |
| Layouts de sala | SpriteFlow (spriteflow.io) | Créditos (~5/uso) | Preset Dungeon + Pixel 16-bit, top-down |
| Mapa visual | Gamelabs AI Map Editor | 20 créditos gratis | Export JSON/PNG/tileset atlas |
| Packs CC0 | Kenney, OpenGameArt, itch.io | Gratis | Placeholders, tiles base, SFX |
| Icons | game-icons.net | Gratis (CC BY 3.0) | Atribución requerida |
| Música IA | Suno / Udio | Free (no comercial) / $10-30 al mes | Solo instrumental/ambient para el MVP |
| SFX IA | ElevenLabs SFX | Pago | Para hits/magia/rugidos |
| SFX CC0 | Kenney Audio, Sonniss GDC, OpenGameArt | Gratis | Base de ~40 clips |

## 13. Riesgos y mitigaciones

| Riesgo | Mitigación |
|---|---|
| Inconsistencia de estilo en IA | Paleta fija `.gpl` + style suffix + remapeo obligatorio en LibreSprite |
| Free tiers sin derechos comerciales | `LICENSE.md` por asset; verificar términos antes de Steam; CC0 como respaldo |
| Litigio de música IA (Sony/UMG) | Plan pago a tiempo, o sustituir por CC0; solo instrumental/ambient |
| Arte de personajes muy costoso | Skeleton único + reskins por capas (no 4 personajes completos) |
| Bosses mal animados = gameplay confuso | Anims por fase (telegrafía → golpe → recovery) con más frames |
| Variedad pobre (4 biomas reutilizando salas) | Variantes de tileset por bioma, enemigos únicos por bioma, props y luz distintas |
