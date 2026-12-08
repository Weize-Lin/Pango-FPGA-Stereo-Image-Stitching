"""Compare actual ModelSim frame dumps with an independent RGB565 scene."""
from pathlib import Path
import numpy as np
from PIL import Image

root = Path(__file__).resolve().parents[1]
y, x = np.indices((720, 1280))
for mode in range(3):
    actual = np.asarray(Image.open(root / 'evidence' / f'frame{mode}.ppm'))
    origin = 640 if mode == 2 else 576
    left = x < 640
    right = (x >= origin) & (x < origin + 640)
    scene_x = np.where(left, x, x - origin + 576)
    r = (scene_x >> 4) & 31
    g = (y >> 3) & 63
    b = ((scene_x >> 4) ^ (y >> 4)) & 31
    expected = np.stack(((r << 3) | (r >> 2), (g << 2) | (g >> 4), (b << 3) | (b >> 2)), axis=-1).astype('uint8')
    expected[~(left | right)] = 0
    mismatch = np.any(actual != expected, axis=-1)
    if mismatch.any():
        yy, xx = np.argwhere(mismatch)[0]
        raise AssertionError(f'mode={mode}: {mismatch.sum()} mismatches, first=({xx},{yy}) actual={actual[yy,xx]} expected={expected[yy,xx]}')
    Image.fromarray(actual).save(root / 'evidence' / f'frame{mode}.png')
    print(f'PASS frame{mode}: 921600 pixels match independent reference')
