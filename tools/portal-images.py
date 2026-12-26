"""Builds the pictures of the mod portal page (docs/portal/images/) and the
mod's thumbnail.png.

Sources: the in-game pictures of tools/showcase.ps1 (tmp/showcase/) and Duo
Stars' icons (..\\duo-stars). Output: light JPEGs, linked from
docs/portal/description.md through raw.githubusercontent.com.

Usage: python tools/portal-images.py
"""
from pathlib import Path

from PIL import Image, ImageDraw, ImageFilter, ImageFont

ROOT = Path(__file__).resolve().parent.parent
DUO = ROOT.parent / "duo-stars"
SHOTS = ROOT / "tmp" / "showcase"
OUT = ROOT / "docs" / "portal" / "images"
FONT = "C:/Windows/Fonts/bahnschrift.ttf"
TEXT = (255, 230, 192)


def save(img, name):
    OUT.mkdir(parents=True, exist_ok=True)
    img.convert("RGB").save(OUT / name, "JPEG", quality=84, optimize=True, progressive=True)
    print(f"{name}: {img.size[0]}x{img.size[1]}, {(OUT / name).stat().st_size // 1024} KB")


def crop(name, box, width=1280):
    """An in-game picture, cropped (left, top, right, bottom in 1920x1080) and resized."""
    img = Image.open(SHOTS / name).convert("RGB").crop(box)
    return img.resize((width, round(img.size[1] * width / img.size[0])), Image.LANCZOS)


def text(img, xy, words, size, fill=TEXT, anchor="la"):
    font = ImageFont.truetype(FONT, size)
    shadow = Image.new("RGBA", img.size, (0, 0, 0, 0))
    ImageDraw.Draw(shadow).text((xy[0] + 2, xy[1] + 3), words, font=font, fill=(0, 0, 0, 230), anchor=anchor)
    img.alpha_composite(shadow.filter(ImageFilter.GaussianBlur(3)))
    ImageDraw.Draw(img).text(xy, words, font=font, fill=fill, anchor=anchor)


def banner():
    img = crop("walk.png", (0, 170, 1920, 650), 1600).convert("RGBA")
    shade = Image.new("RGBA", img.size)
    draw = ImageDraw.Draw(shade)
    for x in range(img.size[0]):
        draw.line([(x, 0), (x, img.size[1])], fill=(12, 11, 14, int(240 * max(0.0, 1 - x / (img.size[0] * 0.72)) ** 0.9)))
    img.alpha_composite(shade)
    text(img, (62, 78), "DUO STARS", 60, fill=(243, 217, 168))
    text(img, (60, 146), "QUALITY OF LIFE", 104)
    text(img, (64, 268), "Six comfort features, one checkbox each", 38, fill=(243, 217, 168))
    save(img, "banner.jpg")


def thumbnail():
    """Duo Stars' sky, with the merged chest of the merge tool."""
    size = 144
    sky = Image.open(DUO / "thumbnail.png").convert("RGBA")
    img = Image.new("RGBA", (size, size))
    top, bottom = sky.getpixel((4, 4)), sky.getpixel((4, size - 5))
    for y in range(size):
        k = y / (size - 1)
        ImageDraw.Draw(img).line([(0, y), (size, y)], fill=tuple(round(a + (b - a) * k) for a, b in zip(top, bottom)))
    for x, y in ((14, 22), (127, 14), (132, 70), (10, 84), (40, 10), (104, 26)):
        ImageDraw.Draw(img).point([(x, y), (x + 1, y), (x, y + 1), (x + 1, y + 1)], fill=(230, 230, 245, 255))
    icon = Image.open(DUO / "graphics" / "icons" / "families" / "merged-storage-chest-1.png").convert("RGBA")
    icon = icon.crop((0, 0, icon.size[1], icon.size[1])).resize((84, 84), Image.LANCZOS)
    img.alpha_composite(icon, ((size - 84) // 2, 10))
    text(img, (size // 2, 99), "DUO STARS", 20, anchor="mt")
    text(img, (size // 2, 121), "QoL", 20, fill=(120, 190, 255), anchor="mt")
    img.save(ROOT / "thumbnail.png")
    print("thumbnail.png")


def main():
    banner()
    save(crop("chests.png", (60, 300, 1860, 780)), "chests.jpg")
    save(crop("walk.png", (60, 170, 1860, 970)), "walk.jpg")
    # our panel only: the rest shows the name of the player
    save(crop("inserter.png", (1278, 128, 1515, 848), 360), "inserters.jpg")
    save(crop("repair.png", (60, 190, 1860, 930)), "repair.jpg")
    save(crop("drills.png", (60, 200, 1860, 930)), "drills.jpg")
    thumbnail()


if __name__ == "__main__":
    main()
