#!/usr/bin/env python3
# Miniaturas de la página del juego en Roblox (1920×1080, 16:9): capturas del juego con el logo o un rótulo encima.
# Uso: python3 assets/miniaturas.py  → assets/pagina/miniatura-*.png (las capturas están en assets/pagina/capturas).
# Para subirlas se copian a ~/Imágenes/bingo-master y se suben como Image con assetPrivacy OpenUse: Roblox solo
# acepta de uso libre las imágenes del icono y de las miniaturas.
import os
import subprocess
import tempfile

from PIL import Image

from dibujos import HERE, OUT, bola, corona, defs, s, star_pts

W, H = 1920, 1080
PAGE = os.path.join(HERE, 'pagina')
SHOTS = os.path.join(PAGE, 'capturas')
BAND = 94  # la franja de arriba tapa la barra de monedas del juego (70 px de la captura) y deja ver las etapas


def svg(body: str) -> Image.Image:
    with tempfile.TemporaryDirectory() as d:
        src, out = os.path.join(d, 'm.svg'), os.path.join(d, 'm.png')
        with open(src, 'w') as f:
            f.write(f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 {W} {H}" width="{W}" height="{H}">{defs()}{body}</svg>')
        subprocess.run(['resvg', src, out], check=True)
        return Image.open(out).convert('RGBA')


def rotulo(text: str, x: float, y: float, size: float, anchor: str = 'middle') -> str:
    """Letras doradas con contorno oscuro y una sombra suave, como el BINGO del icono."""
    t = f'x="{x}" y="{y}" text-anchor="{anchor}" font-family="Rubik" font-weight="900" font-size="{size}" letter-spacing="2"'
    edge = f'stroke="{OUT}" stroke-width="{size * 0.22:.0f}" stroke-linejoin="round"'
    return (f'<text {t} transform="translate(0 {size * 0.08:.0f})" fill="{OUT}" {edge} opacity="0.4">{text}</text>'
            f'<text {t} fill="{OUT}" {edge}>{text}</text><text {t} fill="url(#gold_b)">{text}</text>')


def franja(text: str) -> str:
    return ('<defs><linearGradient id="band" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#2A3690"/>'
            '<stop offset="1" stop-color="#151B4E"/></linearGradient></defs>'
            f'<rect width="{W}" height="{BAND}" fill="url(#band)"/><rect y="{BAND}" width="{W}" height="5" fill="#FFB020"/>'
            + rotulo(text, W / 2, BAND / 2 + 27, 76))


def logo(cx: float, cy: float, k: float) -> str:
    """El logo del menú del juego: B-I-N-G-O en bolas sobre la placa dorada MASTER, con la corona en la N."""
    balls = [('blue', 'B'), ('pink', 'I'), ('lilac', 'N'), ('lime', 'G'), ('gold', 'O')]
    out = [bola((i - 2) * 88, abs(i - 2) * 12, 46, color, letter, (i - 2) * 0.35)
           for i, (color, letter) in sorted(enumerate(balls), key=lambda b: -abs(b[0] - 2))]  # la del centro, delante
    out.append(f'<g transform="translate(0 -64) rotate(-8) scale(0.36) translate(-128 -128)">{corona()}</g>')
    out.append(f'<rect x="-206" y="58" width="412" height="40" rx="9" fill="url(#gold2_b)" {s(6)}/>')
    out += [f'<circle cx="{x}" cy="78" r="5" fill="{OUT}" fill-opacity="0.6"/>' for x in (-191, 191)]
    out.append(f'<rect x="-176" y="44" width="352" height="66" rx="15" fill="url(#gold_b)" {s(6)}/>')
    out += [f'<polygon points="{star_pts(x, 77, 12, 5)}" fill="{OUT}" fill-opacity="0.75"/>' for x in (-150, 150)]
    out.append(f'<text x="0" y="95" text-anchor="middle" font-family="Rubik" font-weight="900" font-size="52" letter-spacing="3" fill="{OUT}">MASTER</text>')
    return f'<g transform="translate({cx} {cy}) scale({k})">{"".join(out)}</g>'


def tapar(im: Image.Image, x0: int, y0: int, x1: int, y1: int) -> None:
    """Borra un texto de la captura: cada fila se rellena con el degradado entre sus dos bordes."""
    px = im.load()
    for y in range(y0, y1):
        a, b = px[x0 - 1, y], px[x1, y]
        for x in range(x0, x1):
            t = (x - x0 + 1) / (x1 - x0 + 1)
            px[x, y] = tuple(round(a[c] + (b[c] - a[c]) * t) for c in range(3))


MINIATURAS = [  # (nombre, captura, x del recorte 16:9, textos que borrar de la captura, lo que va encima)
    ('1-plaza', 'plaza.jpg', 119, [], logo(960, 215, 1.8)),
    ('2-americano', 'americano.jpg', 119, [], franja('¡HASTA 6 CARTONES A LA VEZ!')),
    ('3-loteria', 'loteria.jpg', 119, [(729, 87, 790, 105)], franja('¡LOTERÍA CON DIBUJOS!')),  # el nombre del ganador
    ('4-mascotas', 'mascotas.jpg', 208, [], rotulo('¡COLECCIONA', 50, 150, 104, 'start') + rotulo('MASCOTAS!', 54, 262, 104, 'start')),
    ('5-paseo', 'noria.jpg', 238, [], rotulo('¡PASEA ENTRE PARTIDAS!', 50, 100, 80, 'start')),
]


def main():
    for name, shot, x0, boxes, overlay in MINIATURAS:
        im = Image.open(os.path.join(SHOTS, shot)).convert('RGB')
        for box in boxes:
            tapar(im, *box)
        w = round(im.height * 16 / 9)
        im = im.crop((x0, 0, x0 + w, im.height)).resize((W, H), Image.LANCZOS).convert('RGBA')
        im.alpha_composite(svg(overlay))
        out = os.path.join(PAGE, f'miniatura-{name}.png')
        im.convert('RGB').save(out)
        print(out)


if __name__ == '__main__':
    main()
