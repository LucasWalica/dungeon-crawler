# Assets - Convenciones (v0)

> Estandares fijados en `ART-PIPELINE.md` seccion 1. No se negocian.

## Carpetas

| Carpeta | Contenido |
|---|---|
| `sprites/characters/` | Personajes (1 base humanoide x 4 skins de clase) |
| `sprites/enemies/` | Siluetas base de enemigos + reskins por bioma |
| `sprites/bosses/` | Bosses 64x64 |
| `sprites/effects/` | VFX (proyectiles, explosiones) |
| `tiles/biomes/` | Tilesets autotile 16x16 por bioma |
| `ui/` | HUD, botones, paneles, retratos |
| `audio/music/` | Musica IA (Suno/Udio) |
| `audio/sfx/` | Efectos de sonido |
| `palettes/` | Paletas `.gpl` por bioma |

## Reglas

- Grid: personajes/enemigos 32x32, bosses 64x64, tiles 16x16, icons 32x32.
- Direcciones: 4 (abajo/arriba/izquierda/derecha). Una horizontal se espeja.
- Naming: `entidad_estado_direccion_frame.png` (ej. `warrior_walk_down_0.png`).
- Todo output de IA se remapea a la paleta del bioma en LibreSprite.
- Import en Godot: filtro `nearest`, pixel snap ON.