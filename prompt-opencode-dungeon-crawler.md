# Prompt para OpenCode — Dungeon Crawler co-op

Pega esto como prompt inicial en OpenCode. Está pensado para que primero te haga
preguntas de aclaración (marcadas con [PREGUNTA ABIERTA] más abajo) antes de
generar el plan, no para que empiece a escribir código directamente.

---

## Contexto

Actúa como un diseñador de videojuegos senior con mentalidad de producto y como
arquitecto técnico. Voy a describirte un proyecto de videojuego que quiero
desarrollar en solitario (con tu ayuda como agente de desarrollo). Quiero que,
al final de este documento, generes:

1. Un plan de desarrollo por fases (MVP primero, nada de scope creep).
2. Un desglose de tareas técnicas por sistema.
3. Un desglose de tareas específico para generación de assets con herramientas
   de IA (yo soy el único desarrollador y no tengo experiencia previa en
   videojuegos ni en arte 2D).
4. Antes de generar el plan, hazme preguntas de aclaración sobre cualquier
   punto que necesites cerrar — especialmente los marcados como
   [PREGUNTA ABIERTA].

No empieces a escribir código todavía. Primero quiero cerrar contigo el plan y
las preguntas abiertas.

## Concepto del juego

Dungeon crawler de acción cooperativo (2-4 jugadores), vista top-down, con
combate en tiempo real (no por turnos) inspirado en la sensación de Castlevania
/ Hades / Dead Cells, pero en salas-arena top-down en vez de scroll lateral con
plataformas (decisión tomada para reducir coste de animación y simplificar la
generación procedural).

- Modo historia (un jugador o coop) y modo online, con el mismo sistema de
  progresión de fondo — no hay contenido exclusivo de un modo u otro.
- El objetivo del MVP es tener un loop completo y jugable de principio a fin
  con contenido reducido pero pulido, no un juego grande a medias.

## Core loop de una run

1. El jugador (solo o en party) entra en una mazmorra generada
   proceduralmente.
2. Durante la run puede encontrar **relics/boons temporales** (solo válidos
   para esa run, se pierden al salir — estilo Hades). Dan variedad de build
   dentro de la run.
3. La mazmorra tiene una estructura de grafo de salas con orden garantizado:
   sala inicial → salas intermedias (combate/evento/tienda) → sala de boss al
   final. Sin callejones sin salida raros, siempre existe un camino
   garantizado al boss.
4. Al derrotar al boss (o antes, según se decida), el jugador acumula loot
   encontrado en una "mochila" limitada durante la run.
5. Al salir de la mazmorra (extracción), el jugador elige **3 objetos** de los
   encontrados para llevárselos de forma permanente. El resto se pierde. Esto
   sustituye al loot masivo tradicional y facilita compartir objetos entre
   jugadores (cada jugador tiene su propio drop instanciado, nadie roba loot
   de otro).
6. Los objetos elegidos se pueden equipar (arma + parte de la armadura) de
   forma persistente en el personaje.
7. El personaje sube de nivel y conserva su progreso entre runs. No hay reset
   de personaje tipo roguelite puro.
8. Dificultad de la mazmorra adaptada al nivel/tamaño de la party (parametriza
   spawns: número de enemigos, tier, modificadores — no rediseñar salas por
   dificultad).

### Reliquia de clase (idea a validar)

Cada clase tiene un slot de "reliquia de clase" que solo puede encontrarse y
equiparse durante la run concreta (como los boons de Hades) y da una
habilidad activa o pasiva marcada. No se extrae directamente, pero se puede
extraer un fragmento/receta que, combinado en el hub social entre runs,
permite fabricar una versión permanente más débil de esa reliquia. Esto
genera gancho de rejugabilidad (repetir la mazmorra buscando otra reliquia) y
una capa de crafting entre runs.

[PREGUNTA ABIERTA] ¿Cómo de compleja debería ser esta capa de crafting para
el MVP? ¿Vale una versión mínima (solo intercambiar fragmento por objeto fijo)
o merece la pena posponerla a después del MVP?

## Generación procedural de mazmorras

- Grafo de nodos: sala inicial → N salas intermedias → sala de boss.
- El diseñador (yo) crea un conjunto de plantillas de sala reutilizables
  (objetivo: 30-50 plantillas para el MVP) con variaciones de spawn, en vez
  de diseñar mazmorras completas a mano.
- Dificultad adaptativa: parametrizar spawns según nivel medio de party y
  tamaño de party, no rediseñar salas por dificultad.
- MVP: 2 biomas de 2 bosses cada uno (bioma 1 nivel bajo-medio, bioma 2 nivel
  alto reutilizando salas del bioma 1 con reskin de paleta para ahorrar arte).
  Total 4 bosses, 2 de ellos de dificultad alta.

[PREGUNTA ABIERTA] Número exacto de salas por run y ratio
combate/evento/tienda — quiero que me propongas un rango razonable para un
MVP jugable en 20-30 minutos por run.

## Clases (4 en el MVP, todas desde el principio)

Cada clase es un arquetipo genérico con un rol base reconocible que puede
desviarse bastante de rol según los perks equipados (árbol compacto de
~15-18 nodos por clase, repartido en 3 sub-ramas + nodos puente centrales
disponibles para cualquier build).

1. **Guerrero/Tanque** — recurso: Furia. Arma base: espada+escudo o arma a
   dos manos. Sub-roles: tank puro, berserker DPS melee, bruiser híbrido.
2. **Pícaro/Arquero** — recurso: Combo/energía. Arma base: arco (rango) o
   dagas gemelas (melee rápido), posturas intercambiables. Sub-roles: ranged
   kiter, assassin melee, trapper/control (trampas y venenos).
3. **Clérigo/Mago** — recurso: Maná. Arma base: bastón/tomo. Sub-roles:
   healer/support (curación y buffs de grupo — soporte directo a jugadores),
   damage caster (nukes elementales/sagrados), battle cleric híbrido.
4. **Druida/Elemental** — recurso: Carga elemental/naturaleza (cambia de
   elemento activo). Arma base: garras/foco natural. Sub-roles: elementalista
   AoE, shapeshifter melee, invocador/soporte de terreno (totems, zonas de
   efecto persistentes — soporte indirecto vía control del terreno, distinto
   del soporte directo del clérigo).

Matriz de roles resultante para que una party de 4 amigos siempre pueda
cubrir tank/DPS melee/DPS ranged/soporte incluso repitiendo clase:

| Clase | Tank | DPS melee | DPS ranged | Soporte/control |
|---|---|---|---|---|
| Guerrero | Sí (base) | Sí (perk) | — | — |
| Pícaro | — | Sí (perk) | Sí (base) | Sí (perk, trampas) |
| Clérigo | — | — | Sí (perk) | Sí (base) |
| Druida | Parcial (shapeshift) | Sí (perk) | Sí (perk) | Sí (base, terreno) |

[PREGUNTA ABIERTA] Cómo se desbloquean los nodos del árbol de perks (por
nivel de personaje, puntos de habilidad ganados, ítems específicos, o una
combinación) — necesito una propuesta concreta para el MVP.

## Itemización

- Sistema de bases + prefijos + sufijos (patrón Diablo/PoE clásico) diseñado
  a mano por mí: tabla pequeña de bases de arma/armadura, prefijos y sufijos
  combinables matemáticamente para generar variedad controlada. No usar IA
  para generar stats/balance de items — solo para el arte del icono de cada
  base/rareza.
- Rareza estándar (común/raro/épico/legendario) ponderada por nivel de
  mazmorra, con drop rate bajo para ítems fuertes en niveles altos.
- Los objetos pueden dar una habilidad opcional al equiparlos.

## Multiplayer

- Prioridad alta: coop rápido con amigos (no es un añadido tardío).
- [PREGUNTA ABIERTA] Tamaño de party objetivo (2-4), si hay matchmaking o solo
  invitación directa, si el combate se resuelve en cliente con validación de
  servidor o si el servidor es autoritativo con tick rate bajo, y qué pasa si
  un jugador se desconecta a mitad de run. Quiero que me des una recomendación
  concreta teniendo en cuenta que el backend corre en un VPS de Oracle Free
  Tier (recursos limitados) y que soy un solo desarrollador.

## Restricciones y stack técnico de partida

- Desarrollador único, usando OpenCode para desarrollo agentico.
- Backend en VPS de Oracle Cloud Free Tier.
- Preferencia por juego de escritorio (no web, no móvil).
- Motor propuesto: Godot (2D, exporta a escritorio sin complicaciones, tiene
  networking multiplayer de alto nivel integrado).
- Backend de progreso/mazmorras/inventario en Python (Django o FastAPI,
  familiar para mí) con PostgreSQL, corriendo en Docker en el VPS. El
  combate en tiempo real se resuelve en el cliente Godot; el backend Python
  gestiona seeds de mazmorra, persistencia de personaje/inventario y
  matchmaking de salas — no el tick a tick del combate.
- Mi background es desarrollo web/backend (Python/Django, .NET, Angular,
  Docker, PostgreSQL), sin experiencia previa en desarrollo de videojuegos.

[PREGUNTA ABIERTA] Confirma si Godot + backend Python es razonable dado mi
perfil, o si recomiendas algo distinto para minimizar la curva de
aprendizaje sin sacrificar demasiado en redes/multiplayer.

## Generación de assets — el mayor cuello de botella

Soy el único desarrollador y no tengo experiencia en arte. Los assets son 2D
pixel art (personajes, enemigos, tiles, efectos). Necesito:

- Herramientas de IA para generar sprites y animaciones (ej. herramientas
  especializadas en pixel art con soporte de spritesheets, rig tipo esqueleto
  para animar, rotación en 4/8 direcciones para vista top-down, y
  exportación/plugin compatible con un editor de pixel art tipo Aseprite para
  limpieza final).
- Un pipeline definido: generación con IA → limpieza manual en editor pixel
  art → integración en Godot, con paleta y resolución de sprite fijadas desde
  el principio para mantener consistencia visual entre todos los personajes,
  enemigos y objetos.
- Herramientas de IA también para arte de iconos de objetos (no para stats).
- [PREGUNTA ABIERTA] Investiga y recomiéndame herramientas de IA actuales
  (a fecha de hoy) para pixel art de personajes/animaciones, tiles/tilesets,
  efectos visuales (partículas, hechizos), e iconos de objetos — con foco en
  las que ofrezcan mejor consistencia de estilo entre múltiples generaciones
  y soporte de exportación a spritesheet usable en Godot.

## Lo que te pido que generes al final (después de resolver las preguntas abiertas)

1. **Plan de desarrollo por fases** para el MVP: qué se construye primero
   (prototipo de combate con 1 clase y 1 enemigo antes que nada), qué se
   pospone.
2. **Desglose de tareas técnicas** por sistema (combate, generación
   procedural, backend de progreso, multiplayer, UI/inventario), suficiente
   para ir marcando progreso real.
3. **Desglose de tareas específico de generación de assets con IA**: qué
   assets concretos hacen falta para el MVP (lista de sprites/animaciones/
   tiles/efectos/iconos mínima viable), en qué orden generarlos, y con qué
   herramienta de las recomendadas.
4. **Lista de decisiones aún abiertas** que no se puedan cerrar solo con este
   documento, para que las resolvamos juntos antes de tocar código.

Antes de generar nada de lo anterior, hazme todas las preguntas de
aclaración que necesites — no asumas respuestas a los [PREGUNTA ABIERTA]
señalados arriba ni a nada que no esté explícito en este documento.
