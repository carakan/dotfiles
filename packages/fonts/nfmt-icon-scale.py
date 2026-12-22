#!/usr/bin/env python3
"""Derive Maple Mono NFMT from Maple Mono NFM: same font, taller Nerd Font icons.

Why: the NFM build normalises every icon to the 600/1000 em advance so it fits
exactly one terminal cell, which also makes icons ~80% of the cap height and
visually small. kitty only ever constrains a glyph's *width* (fonts.c
render_bitmap rescales or crops past the cell width; height is never checked
against anything but the line box), so the only free axis is vertical: scale
the icon outlines up in Y, leave advances and every text glyph untouched.

Usage: nfmt-icon-scale.py <src-dir> <dest-dir> [factor]

Expects MapleMono-NFM-{Light,Bold,LightItalic,BoldItalic}.ttf in src-dir and
writes MapleMono-NFMT-*.ttf with the family renamed to "Maple Mono NFMT", so it
installs alongside the stock build and reverting is a kitty.conf line.
"""
import sys
from pathlib import Path

from fontTools.pens.recordingPen import DecomposingRecordingPen
from fontTools.pens.transformPen import TransformPen
from fontTools.pens.ttGlyphPen import TTGlyphPen
from fontTools.ttLib import TTFont

FACES = ("Light", "Bold", "LightItalic", "BoldItalic")
# Room inside the line box, in font units (ascender 1020 / descender -300). Stay
# clear of both edges so nothing is clipped by kitty's cell-height canvas.
TOP_LIMIT, BOTTOM_LIMIT = 1010, -290


def is_icon(cp):
    return 0xE000 <= cp <= 0xF8FF or 0xF0000 <= cp <= 0xFFFFD


def scale_face(src: Path, dest: Path, factor: float) -> dict:
    font = TTFont(src, recalcBBoxes=False, recalcTimestamp=False)
    glyf, gs, cmap = font["glyf"], font.getGlyphSet(), font.getBestCmap()
    icons = {name for cp, name in cmap.items() if is_icon(cp)}
    # Snapshot first: composites must be flattened from the *original* outlines,
    # otherwise a component shared by two icons would be scaled twice.
    snapshot = {name: _record(gs, name) for name in icons}

    changed = skipped = 0
    for name, rec in snapshot.items():
        y0, y1 = _y_range(rec)
        if y0 is None:
            continue
        k = factor
        if y1 > 0:
            k = min(k, TOP_LIMIT / y1)
        if y0 < 0:
            k = min(k, BOTTOM_LIMIT / y0)
        if k <= 1.005:
            skipped += 1
            continue
        pen = TTGlyphPen(gs)
        rec.replay(TransformPen(pen, (1, 0, 0, k, 0, 0)))
        glyph = pen.glyph()
        glyph.recalcBounds(glyf)
        glyf[name] = glyph
        changed += 1

    _rename(font, "NFM", "NFMT")
    font.save(dest, reorderTables=False)
    font.close()
    return {"changed": changed, "skipped": skipped, "icons": len(icons)}


def _record(gs, name):
    rec = DecomposingRecordingPen(gs)
    gs[name].draw(rec)
    return rec


def _y_range(rec):
    ys = [pt[1] for _op, args in rec.value for pt in args
          if isinstance(pt, tuple) and len(pt) == 2]
    return (min(ys), max(ys)) if ys else (None, None)


def _rename(font, old, new):
    for rec in font["name"].names:
        try:
            value = rec.toUnicode()
        except UnicodeDecodeError:
            continue
        if old in value:
            rec.string = value.replace(old, new)


def main():
    if len(sys.argv) < 3:
        sys.exit(__doc__)
    src, dest = Path(sys.argv[1]), Path(sys.argv[2])
    factor = float(sys.argv[3]) if len(sys.argv) > 3 else 1.22
    for face in FACES:
        out = dest / f"MapleMono-NFMT-{face}.ttf"
        stats = scale_face(src / f"MapleMono-NFM-{face}.ttf", out, factor)
        print(f"{out.name}: {stats['changed']}/{stats['icons']} icons scaled, "
              f"{stats['skipped']} left alone")


if __name__ == "__main__":
    main()
