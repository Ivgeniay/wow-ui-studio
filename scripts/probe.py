"""Generate the original 32x32 bottom-up BGRA texture probe."""
from pathlib import Path
from struct import pack


def probe():
    data = bytearray(pack("<BBB9xHHBB", 0, 0, 2, 32, 32, 32, 8))
    for y in range(32):
        for x in range(32):
            rgba = (18, 12, 65, 216)
            if x < 2 or y < 2 or x >= 30 or y >= 30:
                rgba = (0, 0, 0, 0)
            elif 5 <= x <= 8 and 5 <= y <= 26 or 5 <= x <= 19 and 5 <= y <= 8:
                rgba = (10, 248, 231, 255)
            elif abs(x-22) + abs(y-22) <= 6:
                rgba = (255, 44, 131, 255)
            elif 13 <= x <= 16 and 13 <= y <= 16:
                rgba = (255, 226, 18, 255)
            r, g, b, a = rgba
            data.extend((b, g, r, a))
    return bytes(data)


if __name__ == "__main__":
    path = Path(__file__).resolve().parents[1] / "addon/WoWUIStudio/Assets/TextureProbe.tga"
    path.parent.mkdir(exist_ok=True)
    path.write_bytes(probe())
