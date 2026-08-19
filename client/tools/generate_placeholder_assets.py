#!/usr/bin/env python3
"""Genera assets placeholder (formas de color) para el prototipo (Fase 1).

Estos assets son provisionales: se sustituiran por arte real segun
ART-PIPELINE.md. Solo se usan para validar el gameplay.
"""

import struct
import zlib
from pathlib import Path

OUT = Path(__file__).resolve().parents[1] / "assets"


def chunk(tag: bytes, data: bytes) -> bytes:
    return (
        struct.pack(">I", len(data))
        + tag
        + data
        + struct.pack(">I", zlib.crc32(tag + data) & 0xFFFFFFFF)
    )


def png(width: int, height: int, px: list) -> bytes:
    """Codifica una imagen RGBA en PNG (sin dependencias externas)."""
    raw = b""
    for row in px:
        raw += b"\x00"  # filtro 'none' por scanline
        for r, g, b, a in row:
            raw += bytes((r, g, b, a))
    ihdr = struct.pack(">IIBBBBB", width, height, 8, 6, 0, 0, 0)
    return (
        b"\x89PNG\r\n\x1a\n"
        + chunk(b"IHDR", ihdr)
        + chunk(b"IDAT", zlib.compress(raw))
        + chunk(b"IEND", b"")
    )


def cuadrado(w: int, h: int, color, borde=None) -> list:
    """Cuadrado relleno con borde opcional."""
    px = []
    for y in range(h):
        fila = []
        for x in range(w):
            if borde and (x < 2 or y < 2 or x >= w - 2 or y >= h - 2):
                fila.append(borde)
            else:
                fila.append(color)
        px.append(fila)
    return px


def personaje() -> list:
    """32x32: cuerpo azul acero con cabeza mas clara (marca la orientacion)."""
    px = cuadrado(32, 32, (74, 110, 168, 255), borde=(31, 45, 68, 255))
    for y in range(5, 9):
        for x in range(12, 20):
            px[y][x] = (150, 190, 230, 255)
    return px


def slime() -> list:
    """32x32: bulto verde con ojos oscuros (placeholder de enemigo)."""
    px = [[(0, 0, 0, 0)] * 32 for _ in range(32)]
    for y in range(32):
        for x in range(32):
            dx = (x - 15.5) / 13.0
            dy = (y - 17.0) / 11.0
            if dx * dx + dy * dy <= 1.0:
                if dx * dx + dy * dy >= 0.82:
                    px[y][x] = (48, 96, 46, 255)
                else:
                    px[y][x] = (90, 164, 84, 255)
    for ox, oy in ((11, 13), (20, 13)):
        for dy in range(3):
            for dx in range(2):
                px[oy + dy][ox + dx] = (20, 30, 20, 255)
    return px


def suelo() -> list:
    """16x16: suelo gris oscuro con damero sutil."""
    px = []
    for y in range(16):
        fila = []
        for x in range(16):
            claro = (x // 8 + y // 8) % 2 == 0
            fila.append((46, 46, 56, 255) if claro else (40, 40, 49, 255))
        px.append(fila)
    return px


def pared() -> list:
    """16x16: pared mas oscura con borde superior claro."""
    px = []
    for y in range(16):
        fila = []
        for x in range(16):
            if y < 3:
                fila.append((78, 78, 92, 255))
            else:
                fila.append((52, 52, 62, 255))
        px.append(fila)
    return px


def loot() -> list:
    """8x8: moneda dorada placeholder."""
    return cuadrado(8, 8, (226, 178, 58, 255), borde=(120, 90, 20, 255))


def guardar(ruta_rel: str, w: int, h: int, px: list) -> None:
    ruta = OUT / ruta_rel
    ruta.parent.mkdir(parents=True, exist_ok=True)
    ruta.write_bytes(png(w, h, px))
    print(f"generado: {ruta.relative_to(OUT.parents[1])}")


if __name__ == "__main__":
    guardar("sprites/characters/player_placeholder.png", 32, 32, personaje())
    guardar("sprites/enemies/slime_placeholder.png", 32, 32, slime())
    guardar("tiles/biomes/placeholder/floor.png", 16, 16, suelo())
    guardar("tiles/biomes/placeholder/wall.png", 16, 16, pared())
    guardar("sprites/effects/loot_placeholder.png", 8, 8, loot())
    print("Placeholders generados.")