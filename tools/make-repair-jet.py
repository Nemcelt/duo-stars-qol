"""Jet of resin of the repair turret (prototypes/repair-jet.lua): its pictures
(graphics/entity/repair-jet/*.png) and its sound (sound/repair-jet.ogg), both
made from scratch.

    python tools/make-repair-jet.py

Needs Pillow, numpy and imageio_ffmpeg. The colour is a pale blue: the worms of
the game spit green, yellow and red.
"""
import math
import random
import subprocess
from pathlib import Path

import imageio_ffmpeg
import numpy as np
from PIL import Image, ImageDraw, ImageFilter

REPO = Path(__file__).resolve().parent.parent
OUT = REPO / "graphics" / "entity" / "repair-jet"
SS = 4  # supersampling
BODY, EDGE, LIGHT = (159, 214, 232), (96, 158, 184), (242, 251, 255)


def drop(frame, x, y, r, alpha):
    """A bead of resin: a darker rim, the body, and a highlight up left."""
    if r <= 0 or alpha <= 0:
        return
    for color, dx, dy, size, share in ((EDGE, 0, 0, 1, 1), (BODY, 0, 0, 0.84, 1), (LIGHT, -0.28, -0.32, 0.36, 1)):
        layer = Image.new("RGBA", frame.size, (0, 0, 0, 0))
        cx, cy, k = (x + dx * r) * SS, (y + dy * r) * SS, r * size * SS
        ImageDraw.Draw(layer).ellipse((cx - k, cy - k, cx + k, cy + k), fill=color + (int(255 * alpha * share),))
        frame.alpha_composite(layer)


def sheet(name, width, height, frames, columns, paint):
    rows = math.ceil(frames / columns)
    out = Image.new("RGBA", (width * columns, height * rows), (0, 0, 0, 0))
    for i in range(frames):
        frame = Image.new("RGBA", (width * SS, height * SS), (0, 0, 0, 0))
        paint(frame, i)
        out.paste(frame.resize((width, height), Image.LANCZOS), ((i % columns) * width, (i // columns) * height))
    out.save(OUT / f"{name}.png", optimize=True)
    print(f"{name}: {out.size}")


def particle(frame, i):
    """A few beads turning around each other, 8 frames in a loop."""
    turn = 2 * math.pi * i / 8
    for k in range(5):
        a = turn + k * 2.513
        far = (2 + 9 * (k % 3) / 2)
        drop(frame, 24 + math.cos(a) * far, 24 + math.sin(a) * far * 0.8, (7, 5, 4, 5.5, 3)[k], 0.9)


def spine(frame, i):
    """The thread of liquid between the beads; both ends join, it is stretched."""
    w, h = frame.size
    x = np.arange(w) / w * 2 * math.pi
    phase = 2 * math.pi * i / 8
    half = h * (0.24 + 0.06 * np.sin(x + phase) + 0.04 * np.sin(2 * x - phase))
    middle = h / 2 + h * 0.05 * np.sin(x - phase)
    y = np.arange(h)[:, None]
    inside = np.clip((half - np.abs(y - middle)) / SS + 0.5, 0, 1)
    core = np.clip((half * 0.35 - np.abs(y - middle + half * 0.35)) / SS + 0.5, 0, 1)
    rgb = np.array(BODY)[None, None] * (1 - core[..., None]) + np.array(LIGHT)[None, None] * core[..., None]
    pixels = np.dstack([rgb, inside * 185]).astype("uint8")
    frame.paste(Image.fromarray(pixels, "RGBA"))


def film(frame, beads, alpha):
    """Beads (x, y, r) melted into one see-through film: rim, body, highlights."""
    mask = Image.new("L", frame.size, 0)
    draw = ImageDraw.Draw(mask)
    for x, y, r in beads:
        draw.ellipse(((x - r) * SS, (y - r * 0.82) * SS, (x + r) * SS, (y + r * 0.82) * SS), fill=255)
    soft = np.asarray(mask.filter(ImageFilter.GaussianBlur(2.2 * SS)), float) / 255
    inside = np.clip((soft - 0.42) * 9, 0, 1)
    rim = inside * np.clip((0.74 - soft) * 5, 0, 1)
    up = np.asarray(mask.filter(ImageFilter.GaussianBlur(1.4 * SS)), float) / 255
    slope = np.clip(np.roll(up, (-2 * SS, -SS), (0, 1)) - np.roll(up, (2 * SS, SS), (0, 1)), 0, 1)  # lit from up left
    light = inside * np.clip(slope * 2.2 - 0.35, 0, 1)
    rgb = np.array(BODY) * (1 - rim[..., None]) + np.array(EDGE) * rim[..., None]
    rgb = rgb * (1 - light[..., None]) + np.array(LIGHT) * light[..., None]
    share = inside * (0.42 + 0.30 * rim + 0.45 * light) * alpha
    frame.alpha_composite(Image.fromarray(np.dstack([rgb, np.clip(share, 0, 1) * 255]).astype("uint8"), "RGBA"))


def splash(size, blobs, seed):
    """`blobs` patches of resin on the building: it stays in sight under them."""
    rng = random.Random(seed)
    c = size / 2
    coat = [(k * 2.4 + rng.uniform(-0.4, 0.4), math.sqrt((k + 0.4) / blobs), rng.uniform(4, 8) + size / 80, rng.uniform(0, 0.12)) for k in range(blobs)]
    flying = [(rng.uniform(0, 6.283), rng.uniform(0.55, 1), rng.uniform(1.4, 2.8)) for _ in range(blobs)]

    def paint(frame, i):
        p = i / 23
        fade = min(1, (1 - p) / 0.5)
        beads = []
        for angle, far, r, late in coat:  # spreads, then dries out
            q = min(1, max(0, (p - late) / 0.16))
            spread = far * size * 0.36 * (0.4 + 0.6 * q)
            if q > 0:
                beads.append((c + math.cos(angle) * spread, c + math.sin(angle) * spread * 0.8 + 3 * p, r * q * (0.6 + 0.4 * fade)))
        if beads:
            film(frame, beads, fade)
        if p < 0.4:  # droplets thrown up around it
            q = (p + 0.03) / 0.43
            for angle, far, r in flying:
                reach = far * size * 0.44 * q
                drop(frame, c + math.cos(angle) * reach, c + math.sin(angle) * reach * 0.75 - size * 0.3 * q * (1 - q),
                     r * (1 - 0.4 * q), 0.85 * (1 - q ** 3))
    return paint


RATE = 44100


def sound():
    """A garden hose heard from afar: soft air, nothing sharp."""
    t = np.arange(int(0.9 * RATE)) / RATE
    rng = np.random.default_rng(21)
    freqs = np.fft.rfftfreq(len(t), 1 / RATE)
    octaves = np.log2(np.maximum(freqs, 1))
    shape = sum(g * np.exp(-0.5 * ((octaves - np.log2(hz)) / w) ** 2) for hz, w, g in ((700, 0.6, 1), (1300, 0.4, 0.5)))
    spectrum = shape / np.sqrt(np.maximum(freqs, 20)) * np.exp(2j * np.pi * rng.random(len(freqs)))
    spectrum[freqs < 25] = 0
    wave = np.fft.irfft(spectrum, len(t)) * (0.8 + 0.2 * np.sin(2 * np.pi * 17 * t))
    wave *= np.minimum(1, t / 0.08) * np.clip((0.85 - t) / 0.45, 0, 1) ** 1.5
    wave *= 0.55 / np.abs(wave).max()
    path = REPO / "sound" / "repair-jet.ogg"
    path.parent.mkdir(exist_ok=True)
    subprocess.run([imageio_ffmpeg.get_ffmpeg_exe(), "-v", "error", "-y", "-f", "f32le", "-ar", str(RATE), "-ac", "1", "-i", "-",
                    "-map_metadata", "-1", "-fflags", "+bitexact", "-flags:a", "+bitexact",
                    "-c:a", "libvorbis", "-q:a", "5", str(path)], input=wave.astype("<f4").tobytes(), check=True)
    print(f"sound: peak {np.abs(wave).max():.2f}, {path.stat().st_size // 1024} KB")


if __name__ == "__main__":
    OUT.mkdir(parents=True, exist_ok=True)
    sheet("particle", 48, 48, 8, 8, particle)
    sheet("spine", 64, 20, 8, 8, spine)
    sheet("splash-small", 96, 96, 24, 6, splash(96, 11, 3))
    sheet("splash-large", 208, 208, 24, 6, splash(208, 34, 8))
    sound()
