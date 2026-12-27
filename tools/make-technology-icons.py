"""Draws the technology icons of prototypes/character.lua, from the drawings
of the mission rewards of Duo Stars (..\\duo-stars\\tools\\make-graphics.py).

Usage: python tools/make-technology-icons.py
Writes graphics/technology/*.png.
"""
import importlib.util
import os

REPO = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..")
OUT = os.path.join(REPO, "graphics", "technology")

spec = importlib.util.spec_from_file_location("duo_graphics", os.path.join(REPO, "..", "duo-stars", "tools", "make-graphics.py"))
duo = importlib.util.module_from_spec(spec)
spec.loader.exec_module(duo)
duo.plus_badge = lambda *_, **__: None   # the game adds its own badge there

os.makedirs(OUT, exist_ok=True)
for name, draw in {"long-reach": duo.more_reach, "large-inventory": duo.more_slots}.items():
    draw(256).save(os.path.join(OUT, name + ".png"), optimize=True)
