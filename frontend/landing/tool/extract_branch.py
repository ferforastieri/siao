"""Extract the real flower branches from the Sião logo for the landing page.

The landing used to draw the branches as SVG. This script cuts the left vine,
its mirror for the right side and a small rose sprig out of the logo artwork,
keeping the original transparency and resolution.

Source: frontend/app/assets/brand/family-logo.png (1024x1024, RGBA).
Output: frontend/landing/web/assets/brand/branch-left.png,
        branch-right.png and sprig.png.

Run from the repository root:

    python3 frontend/landing/tool/extract_branch.py

Requires Pillow (pip install pillow).
"""

from pathlib import Path

from PIL import Image, ImageChops, ImageDraw, ImageFilter

ROOT = Path(__file__).resolve().parents[3]
SOURCE = ROOT / "frontend/app/assets/brand/family-logo.png"
OUTPUT = ROOT / "frontend/landing/web/assets/brand"

# Polygon that keeps the left vine and fades out the central "S", the central
# rose and their leaves. Coordinates are in the 1024x1024 source.
VINE_POLYGON = [
    (100, 50),
    (390, 50),
    (390, 240),
    (382, 300),
    (352, 400),
    (346, 430),
    (346, 700),
    (368, 760),
    (376, 900),
    (376, 960),
    (100, 960),
]

SPRIG_BOX = (250, 220, 400, 365)


def fade_edges(image: Image.Image) -> Image.Image:
    """Soften the top and bottom ends so the vine blends into the page."""
    alpha = image.getchannel("A")
    width, height = image.size
    gradient = Image.new("L", image.size, 255)
    draw = ImageDraw.Draw(gradient)
    for y in range(height):
        value = 255
        if y < 40:
            value = int(255 * y / 40)
        if y > height - 90:
            value = int(255 * (height - y) / 90)
        if value < 255:
            draw.line([(0, y), (width, y)], fill=value)
    image.putalpha(ImageChops.multiply(alpha, gradient))
    return image


def extract_vine(source: Image.Image) -> Image.Image:
    mask = Image.new("L", source.size, 0)
    ImageDraw.Draw(mask).polygon(VINE_POLYGON, fill=255)
    mask = mask.filter(ImageFilter.GaussianBlur(10))
    alpha = ImageChops.multiply(source.getchannel("A"), mask)
    # Drop the faint haze left by the blurred border.
    alpha = alpha.point(lambda value: 0 if value < 12 else value)
    vine = source.copy()
    vine.putalpha(alpha)
    vine = vine.crop(vine.getbbox())
    return fade_edges(vine)


def extract_sprig(source: Image.Image) -> Image.Image:
    sprig = source.crop(SPRIG_BOX)
    mask = Image.new("L", sprig.size, 0)
    ImageDraw.Draw(mask).ellipse(
        (4, 4, sprig.size[0] - 5, sprig.size[1] - 5),
        fill=255,
    )
    mask = mask.filter(ImageFilter.GaussianBlur(8))
    sprig.putalpha(ImageChops.multiply(sprig.getchannel("A"), mask))
    return sprig.crop(sprig.getbbox())


def main() -> None:
    source = Image.open(SOURCE).convert("RGBA")
    OUTPUT.mkdir(parents=True, exist_ok=True)

    left = extract_vine(source)
    left.save(OUTPUT / "branch-left.png")
    left.transpose(Image.FLIP_LEFT_RIGHT).save(OUTPUT / "branch-right.png")
    extract_sprig(source).save(OUTPUT / "sprig.png")

    for name in ("branch-left.png", "branch-right.png", "sprig.png"):
        with Image.open(OUTPUT / name) as image:
            print(f"{name}: {image.width}x{image.height}")


if __name__ == "__main__":
    main()
