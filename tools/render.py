"""Bake the supplied SlotMachineAnimated set. No Lottie code runs in Raycast."""

from concurrent.futures import ThreadPoolExecutor
from pathlib import Path
from tempfile import TemporaryDirectory
import gzip
import hashlib
import json
import math
import subprocess
import sys

from PIL import Image

SIZE = 448  # 224 pt @2x
CLI = Path(sys.argv[1] if len(sys.argv) > 1 else '.build/tlottie/release/tlottie-cli').resolve()
ART = Path('artwork')
OUT = Path('assets')
DOCS = json.loads((ART / 'manifest.json').read_text())['documents']


def render(work, number, frame):
    out = work / f'{number}-{frame}.png'
    subprocess.run([CLI, 'render', work / f'{number}.json', str(frame), str(SIZE), out],
                   stdout=subprocess.DEVNULL, check=True)
    with Image.open(out) as png:
        image = png.convert('RGBA')
    out.unlink()
    return image


def atlas(work, pool, name, numbers):
    # The spin loop and all five possible endings for a reel share a texture.
    # Keep every timing sample, but store repeated images only once.
    ids, tiles, clips = {}, [], {}
    for number in numbers:
        doc = DOCS[number]
        raw = (ART / doc['tgs']).read_bytes()
        assert hashlib.sha256(raw).hexdigest() == doc['sha256']
        assert doc['index'] == number and doc['fr'] == 60 and doc['ip'] == 0
        (work / f'{number}.json').write_bytes(gzip.decompress(raw))
        frames = []
        for image in pool.map(lambda f: render(work, number, f), range(doc['op'])):
            digest = hashlib.sha256(image.tobytes()).digest()
            if digest not in ids:
                ids[digest] = len(tiles)
                box = image.getbbox()
                tiles.append((box, image.crop(box)))
            frames.append(ids[digest])
        clips[str(number)] = frames

    boxes = list(zip(*(box for box, _ in tiles)))
    x, y = min(boxes[0]), min(boxes[1])
    w, h = max(boxes[2]) - x, max(boxes[3]) - y
    # One clear texel on all sides avoids sampling a neighbour when scaled.
    cols = math.ceil(math.sqrt(len(tiles) * (h + 2) / (w + 2)))
    rows = math.ceil(len(tiles) / cols)
    sheet = Image.new('RGBA', ((w + 2) * cols, (h + 2) * rows))
    for i, (box, tile) in enumerate(tiles):
        sheet.paste(tile, ((i % cols) * (w + 2) + 1 + box[0] - x,
                           (i // cols) * (h + 2) + 1 + box[1] - y))
    print(f'{name}: {len(tiles)} tiles, {w}x{h}, atlas {sheet.size}', flush=True)
    sheet.save(OUT / f'{name}.png')
    return dict(name=name, x=x, y=y, w=w, h=h, columns=cols, clips=clips)


def main():
    with TemporaryDirectory() as tmp, ThreadPoolExecutor(max_workers=5) as pool:
        work = Path(tmp)
        sheets = [atlas(work, pool, name, numbers) for name, numbers in [
            ('cabinet', [1]), ('left', range(3, 9)), ('middle', range(9, 15)),
            ('right', range(15, 21)), ('cover', [2]),
        ]]
        (OUT / 'frames.json').write_text(json.dumps(dict(size=SIZE, sheets=sheets)) + '\n')
        icon = Image.new('RGBA', (SIZE, SIZE))
        for number, frame in [(1, 5), (3, 130), (9, 130), (15, 130), (2, 39)]:
            icon.alpha_composite(render(work, number, frame))
        icon.resize((512, 512), Image.Resampling.LANCZOS).save(OUT / 'icon.png')


if __name__ == '__main__':
    main()
