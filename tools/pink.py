"""Build Pink Glitter from the baked camera-locked parts of the machine."""
from pathlib import Path
import json
import math
import numpy as np
from PIL import Image, ImageDraw, ImageFilter

ROOT = Path('assets')
OUT = ROOT / 'pink'
OUT.mkdir(exist_ok=True)
atlas = json.loads((ROOT / 'frames.json').read_text())
N = atlas['size']
assert N == 448  # artwork coordinates, in pixels
Y, X = np.mgrid[:N, :N]
rng = np.random.default_rng(777)


def tint(levels, stops):
    rgb = [bytes.fromhex(color) for color in stops.values()]
    lut = np.array([np.interp(np.arange(256), list(stops), values) for values in zip(*rgb)]).T
    return lut[np.uint8(np.clip(levels, 0, 255))]


def diamond(draw, x, y, r, color, scale=1):
    # Concave four-point glints; highlights are a little taller than wide.
    points = [(0, -1), (.18, -.24), (.84, 0), (.18, .24), (0, 1), (-.18, .24), (-.84, 0), (-.18, -.24)]
    draw.polygon([((x+dx*r)*scale, (y+dy*r)*scale) for dx, dy in points], fill=color)


# Fine foil is attached to the case, not regenerated every frame.
foil = Image.new('RGBA', (N, N))
pen = ImageDraw.Draw(foil)
for _ in range(2850):
    x, y = rng.integers(32, 365), rng.integers(54, 416)
    if 128 < y < 333 or (y > 385 and x > 361):
        continue
    r = rng.choice([.3, .7, 1, 1.65], p=[.43, .32, .2, .05])
    c = [(255, 255, 249), (255, 244, 181), (255, 201, 255), (182, 63, 165)][rng.integers(4)]
    pen.ellipse((x-r, y-r, x+r, y+r), fill=(*c, int(rng.integers(65, 200))))
for x,y,r in [(114,102,7),(138,92,4),(172,92,9),(235,92,9),(268,93,4),(293,102,7),
              (71,365,6),(98,351,3),(121,398,5),(279,369,4),(311,358,7),(329,395,4)]:
    diamond(pen, x, y, r, '#fffbdc')

# A raised gold-edged heart jewel with its own inset ruby and gleam.
S = 4
badge = Image.new('RGBA', (N*S,N*S))
pen = ImageDraw.Draw(badge)
for size, cy, color in [(20,93,'#ad2266'),(19,91,'#fff5b0'),(16,91,'#ffb53b'),(14,91,'#b41b66'),(12,92,'#ff408d')]:
    path = [(203+size*math.sin(t)**3, cy-size*(13*math.cos(t)-5*math.cos(2*t)-2*math.cos(3*t)-math.cos(4*t))/16)
            for t in np.linspace(0, 2*math.pi, 160)]
    pen.polygon([(x*S,y*S) for x,y in path], fill=color)
pen.ellipse((194*S,86*S,200*S,90*S), fill='#fff5f7')
for i in range(-4, 5):
    x = 203 + i * 31
    r = 5 if i % 2 == 0 else 3.8
    for delta, dy, color in [(1.8,1,'#c3227e'),(1.3,0,'#ffcc6a'),(0,0,'#fffdea')]:
        rad = r+delta
        pen.ellipse(((x-rad)*S,(361+dy-rad)*S,(x+rad)*S,(361+dy+rad)*S),fill=color)
badge = badge.resize((N,N), Image.Resampling.LANCZOS)
foil.alpha_composite(badge)

# Retain the highlight and shadow structure of the original painted metal.
metal = {0:'520945',48:'781056',78:'b22078',106:'db3184',135:'ef5da6',160:'ff81b7',
         197:'ffa6d3',221:'ffcae5',233:'fff4fc',255:'ffffff'}
jewel = {0:'610741',60:'94125c',145:'cd0061',182:'ea0873',238:'ff2984',255:'ff62bc'}


def paint(frame, cabinet):
    rgba = np.asarray(frame)
    r,g,b = rgba[:,:,:3].astype(float).transpose(2,0,1)
    lum = .22*r + .67*g + .11*b
    rgb = tint(lum, metal)
    if cabinet:
        drum = (Y >= 120) & (X > 53) & (X < 353)
        ivory = tint(lum,{0:'4e1538',110:'9f537e',145:'bd779c',205:'efbbc9',246:'fff0f2',255:'fffafb'})
        rgb[drum] = ivory[drum]
    else:
        arch = (Y < 120) & (r > b+44)
        glaze = tint(Y, {0:'ffd0ed',70:'ffc6ec',85:'ff88cb',98:'fc43aa',108:'df1a81',120:'a70562'})
        glaze[g < 85] = [159, 20, 91]
        glaze[(b > 100) & (g >= 85)] = [255, 240, 168]
        rgb[arch] = glaze[arch]
        # Broad specular streak on the lower bevel.
        gleam = np.exp(-((X+Y*.5-304)/27)**2) * ((Y>341) & (Y<378))
        rgb += (255-rgb)*gleam[:,:,None]*.32
    red = (r > b+32) & ((Y < 84) if cabinet else (X > 362))
    cherry = tint(r,jewel)
    cherry += (255-cherry)*np.clip(g/160,0,1)[:,:,None]
    rgb[red] = cherry[red]
    result = Image.fromarray(np.uint8(rgb)).convert('RGBA')
    if not cabinet:
        result.alpha_composite(foil)
    result.putalpha(frame.getchannel('A'))
    return result


for sheet in (atlas['sheets'][0],atlas['sheets'][-1]):
    name = sheet['name']
    original = Image.open(ROOT / f'{name}.png').convert('RGBA')
    result = Image.new('RGBA', original.size)
    w,h,c = sheet['w'],sheet['h'],sheet['columns']
    x,y = sheet['x'],sheet['y']
    for i in sorted(set(next(iter(sheet['clips'].values())))):
        a,b = i%c*(w+2)+1, i//c*(h+2)+1
        frame = Image.new('RGBA', (N,N))
        frame.paste(original.crop((a,b,a+w,b+h)), (x,y))
        out = paint(frame, name == 'cabinet').crop((x,y,x+w,y+h))
        # Zero transparent RGB for a compact atlas.
        out.paste((0,0,0,0), mask=out.getchannel('A').point(lambda alpha: 255 if not alpha else 0))
        result.paste(out,(a,b))
    assert result.getchannel('A').tobytes() == original.getchannel('A').tobytes()
    result.save(OUT / f'{name}.png')

# A separate translucent sprite for twinkles on top of the case.
glint = Image.new('RGBA',(128,128))
diamond(ImageDraw.Draw(glint),64,64,59,'#ffdb8d')
glow = glint.filter(ImageFilter.GaussianBlur(10))
glow.alpha_composite(glint)
diamond(ImageDraw.Draw(glow),64,64,47,'#ffffff')
glow.save(OUT / 'glint.png')
