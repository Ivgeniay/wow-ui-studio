"""Generate top-origin BGRA disks with a four-pixel transparent gutter."""
from pathlib import Path
import struct
import math


def disk(inner):
    data = bytearray(struct.pack("<BBB9xHHBB", 0, 0, 2, 128, 128, 32, 40))
    for y in range(-64, 64):
        for x in range(-64, 64):
            d = math.hypot(x + .5, y + .5)
            if abs(d - 60) < 1 or inner and abs(d - inner) < 1:
                hits = sum(inner**2 <= (x+(i+.5)/8)**2 + (y+(j+.5)/8)**2 <= 3600
                           for i in range(8) for j in range(8))
                a = round(hits * 255 / 64)
            else:
                a = 255 if inner <= d <= 60 else 0
            data.extend((255, 255, 255, a))
    return bytes(data)


if __name__ == "__main__":
    for name, radius in [("Disk", 0), ("Ring", 51)]:
        (Path(__file__).resolve().parents[1] / "addon/WoWUIStudio/Assets" /
         (name + ".tga")).write_bytes(disk(radius))
