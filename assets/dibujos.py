#!/usr/bin/env python3
# Dibujos de Bingo Master: las 36 cartas de la Lotería, la corona, el aplauso, los sellos de los marcadores, los iconos de la tienda
# y las insignias.
# Cada dibujo es un SVG escrito a mano (contorno oscuro, colores con degradado y un brillo) que resvg pasa a PNG
# de 256×256 en assets/iconos/. Uso: python3 assets/dibujos.py [hoja.png]  (la hoja es una muestra de todos).
# Para subirlos, Studio (con Vinegar) solo ve ~/Documentos y ~/Imágenes: se copian a ~/Imágenes/bingo-master.
import base64
import math
import os
import subprocess
import sys
import tempfile

HERE = os.path.dirname(os.path.abspath(__file__))
DEST = os.path.join(HERE, 'iconos')
RENDERS = os.path.join(HERE, 'renders')  # mascotas 3D fotografiadas en Studio sobre verde, ya sin fondo
OUT, SW = '#20183F', 9  # color y grosor del contorno

PAL = {  # degradados: (arriba, abajo)
    'gold': ('#FFEA8F', '#FFB020'),
    'gold2': ('#FFD45E', '#E38B14'),
    'orange': ('#FFC46E', '#FF7A1F'),
    'orange2': ('#FF9C4A', '#E8541A'),
    'red': ('#FF7E7E', '#E0263E'),
    'pink': ('#FFA3CC', '#FF3E8E'),
    'blue': ('#8ADCFF', '#2290FF'),
    'wing': ('#5FB4FF', '#1B5FD0'),
    'cyan': ('#C2F8FF', '#36CBEF'),
    'green': ('#A8EE70', '#33A852'),
    'dgreen': ('#5ED07E', '#1C7445'),
    'brown': ('#D9A06C', '#8A5230'),
    'tan': ('#F8D49C', '#D99A50'),
    'white': ('#FFFFFF', '#D9E2F4'),
    'gray': ('#E8ECF6', '#98A2C0'),
    'steel': ('#AFC3EA', '#4F659C'),
    'purple': ('#D2AEFF', '#7E50F0'),
    'dpurple': ('#7E66BE', '#2C2156'),
    'skin': ('#FFE0C2', '#F2A878'),
    'yellow': ('#FFF8BE', '#FFD03A'),
    'lilac': ('#ECE6FF', '#A99CE0'),
    'cream': ('#FFFAF0', '#F2D6B0'),
    'paw': ('#E8A878', '#A45E36'),
    'flame': ('#FFE066', '#FF5A24'),
    'fire1': ('#FF6A3D', '#FFA12E'),
    'fire2': ('#FFB33C', '#FFE25A'),
    'lime': ('#DDFF8F', '#7CC41A'),
    'sakura': ('#FFE6F1', '#FF9CC4'),
}


def defs() -> str:
    # cada color en dos versiones: "x" (luz de arriba común a todo el dibujo) y "x_b" (degradado propio de la forma)
    out = []
    for name, (a, b) in PAL.items():
        stops = f'<stop offset="0" stop-color="{a}"/><stop offset="1" stop-color="{b}"/>'
        out.append(f'<linearGradient id="{name}" gradientUnits="userSpaceOnUse" x1="0" y1="24" x2="0" y2="232">{stops}</linearGradient>')
        out.append(f'<linearGradient id="{name}_b" x1="0" y1="0" x2="0" y2="1">{stops}</linearGradient>')
    return '<defs>' + ''.join(out) + '</defs>'


def s(w=SW, color=OUT) -> str:
    return f'stroke="{color}" stroke-width="{w}" stroke-linejoin="round" stroke-linecap="round"'


def pts(*ps) -> str:
    return ' '.join(f'{x:.1f},{y:.1f}' for x, y in ps)


def star_pts(cx, cy, R, r, n=5, rot=-90) -> str:
    ps = []
    for i in range(2 * n):
        a = math.radians(rot + i * 180 / n)
        rr = R if i % 2 == 0 else r
        ps.append((cx + rr * math.cos(a), cy + rr * math.sin(a)))
    return pts(*ps)


def sparkle(x, y, r, fill='#FFFFFF', w=5) -> str:
    k = r * 0.18
    d = f'M {x},{y - r} Q {x + k},{y - k} {x + r},{y} Q {x + k},{y + k} {x},{y + r} Q {x - k},{y + k} {x - r},{y} Q {x - k},{y - k} {x},{y - r} Z'
    return f'<path d="{d}" fill="{fill}" {s(w) if w else ""}/>'


def hl(d, w=9, o=0.55) -> str:  # brillo: trazo blanco suave
    return f'<path d="{d}" fill="none" stroke="#FFFFFF" stroke-opacity="{o}" stroke-width="{w}" stroke-linecap="round" stroke-linejoin="round"/>'


def union(shapes, fill, w=SW) -> str:
    """Varias formas con un solo contorno por fuera (sin costuras entre ellas): primero todas en oscuro y más gordas,
    luego todas con su color. Una forma es una etiqueta sin relleno ni trazo, o ('tube', d, ancho) para un trazo grueso."""
    back, front = [], []
    for sh in shapes:
        if isinstance(sh, tuple):
            _, d, width = sh
            back.append(f'<path d="{d}" fill="none" stroke="{OUT}" stroke-width="{width + 2 * w}" stroke-linecap="round" stroke-linejoin="round"/>')
            front.append(f'<path d="{d}" fill="none" stroke="{fill}" stroke-width="{width}" stroke-linecap="round" stroke-linejoin="round"/>')
        else:
            back.append(sh.replace('/>', f' fill="{OUT}" stroke="{OUT}" stroke-width="{2 * w}" stroke-linejoin="round"/>'))
            front.append(sh.replace('/>', f' fill="{fill}"/>'))
    return ''.join(back) + ''.join(front)


def tube(d, width, fill, w=SW) -> str:
    return union([('tube', d, width)], fill, w)


def eye(x, y, r=11) -> str:
    return (f'<circle cx="{x}" cy="{y}" r="{r}" fill="#FFFFFF" {s(4)}/><circle cx="{x + 2}" cy="{y + 2}" r="{r * 0.5}" fill="{OUT}"/>'
            f'<circle cx="{x - 1}" cy="{y - 1}" r="{r * 0.22}" fill="#FFFFFF"/>')


# ---------------------------------------------------------------- Lotería (en el orden de Bingo.DECK)

def sol():
    out = []
    for i in range(12):
        a = math.radians(i * 30 - 90)
        L, w, r0 = (118 if i % 2 == 0 else 100), math.radians(10.5), 58
        p1 = (128 + r0 * math.cos(a - w), 128 + r0 * math.sin(a - w))
        p2 = (128 + L * math.cos(a), 128 + L * math.sin(a))
        p3 = (128 + r0 * math.cos(a + w), 128 + r0 * math.sin(a + w))
        out.append(f'<polygon points="{pts(p1, p2, p3)}" fill="url(#orange)" {s()}/>')
    out.append('<defs><radialGradient id="sunr" cx="0.42" cy="0.38" r="0.7"><stop offset="0" stop-color="#FFF6B8"/>'
               '<stop offset="0.55" stop-color="#FFD84A"/><stop offset="1" stop-color="#FFB21E"/></radialGradient></defs>')
    out.append(f'<circle cx="128" cy="128" r="66" fill="url(#sunr)" {s()}/>')
    out.append(hl('M 90,114 A 40,40 0 0 1 116,86', 11, 0.7))
    return ''.join(out)


def luna():
    x1, y1, r1, x2, y2, r2 = 118, 134, 96, 166, 102, 84
    dx, dy = x2 - x1, y2 - y1
    d = math.hypot(dx, dy)
    a = (r1 * r1 - r2 * r2 + d * d) / (2 * d)
    h = math.sqrt(r1 * r1 - a * a)
    xm, ym = x1 + a * dx / d, y1 + a * dy / d
    p, q = (xm + h * dy / d, ym - h * dx / d), (xm - h * dy / d, ym + h * dx / d)
    top, bot = (p, q) if p[1] < q[1] else (q, p)
    path = (f'M {top[0]:.1f},{top[1]:.1f} A {r1},{r1} 0 1 0 {bot[0]:.1f},{bot[1]:.1f} '
            f'A {r2},{r2} 0 0 1 {top[0]:.1f},{top[1]:.1f} Z')
    craters = ''.join(f'<circle cx="{x}" cy="{y}" r="{r}" fill="#E2A920" fill-opacity="0.45"/>' for x, y, r in ((70, 150, 12), (98, 198, 8), (60, 108, 6)))
    return (f'<path d="{path}" fill="url(#yellow)" {s()}/>' + craters + hl('M 42,150 C 42,118 56,88 80,68', 10, 0.65)
            + sparkle(198, 66, 20, '#FFE36E') + sparkle(178, 140, 13, '#FFE36E'))


def estrella():
    return (f'<polygon points="{star_pts(128, 138, 116, 52)}" fill="url(#gold)" {s()}/>'
            f'<polygon points="{star_pts(128, 138, 62, 28)}" fill="#FFFFFF" fill-opacity="0.3"/>'
            + hl('M 96,100 L 112,76', 10, 0.65))


HEART = 'M128,220 C 50,166 20,120 38,80 C 56,40 108,38 128,80 C 148,38 200,40 218,80 C 236,120 206,166 128,220 Z'


def corazon():
    return f'<path d="{HEART}" fill="url(#red)" {s()}/>' + hl('M 62,92 C 66,74 80,64 96,64', 11, 0.65)


def campana():
    body = ('M 128,58 C 86,58 72,94 72,130 L 70,156 C 66,172 52,180 50,192 L 206,192 C 204,180 190,172 186,156 '
            'L 184,130 C 184,94 170,58 128,58 Z')
    return (f'<circle cx="128" cy="214" r="17" fill="url(#gold2)" {s()}/>'
            f'<path d="{body}" fill="url(#gold)" {s()}/>'
            f'<rect x="40" y="184" width="176" height="26" rx="13" fill="url(#gold2)" {s()}/>'
            f'<circle cx="128" cy="48" r="13" fill="url(#gold)" {s()}/>'
            + hl('M 98,96 C 94,112 92,132 92,156', 12, 0.6) + hl('M 56,192 L 92,192', 5, 0.5))


def mundo():
    land = [
        'M 66,66 C 92,46 136,52 142,78 C 148,100 120,104 112,124 C 104,144 84,134 76,116 C 68,98 50,84 66,66 Z',
        'M 116,144 C 136,138 152,152 148,174 C 144,196 130,216 118,218 C 108,202 112,182 104,166 C 98,152 102,146 116,144 Z',
        'M 178,88 C 200,80 226,100 228,126 C 230,152 210,172 192,162 C 178,154 188,134 174,124 C 162,116 160,96 178,88 Z',
    ]
    return ('<defs><clipPath id="globe"><circle cx="128" cy="128" r="98"/></clipPath></defs>'
            + '<circle cx="128" cy="128" r="98" fill="url(#blue)"/>'
            + '<g clip-path="url(#globe)">' + ''.join(f'<path d="{d}" fill="url(#green)" {s(6)}/>' for d in land) + '</g>'
            + f'<circle cx="128" cy="128" r="98" fill="none" {s()}/>' + hl('M 60,100 A 72,72 0 0 1 98,58', 10, 0.6))


def pino():
    out = f'<rect x="110" y="190" width="36" height="40" rx="6" fill="url(#brown)" {s()}/>'
    for t in (((128, 98), (34, 202), (222, 202)), ((128, 64), (52, 154), (204, 154)), ((128, 26), (72, 106), (184, 106))):
        out += f'<polygon points="{pts(*t)}" fill="url(#green)" {s()}/>'
    return out + hl('M 108,62 L 94,82', 8, 0.5) + hl('M 96,112 L 78,134', 8, 0.5) + hl('M 86,160 L 64,186', 8, 0.5)


def pescado():
    scales = ('M 136,100 C 146,110 146,124 136,132 M 160,106 C 170,116 170,130 160,138 M 136,134 C 146,144 146,158 136,166 '
              'M 112,116 C 120,124 120,136 112,144')
    return (f'<path d="M 172,128 L 230,78 C 220,112 220,144 230,178 Z" fill="url(#orange2)" {s()}/>'
            f'<path d="M 82,82 C 98,44 152,42 166,88 Z" fill="url(#orange2)" {s()}/>'
            f'<path d="M 96,176 C 106,206 138,208 150,176 Z" fill="url(#orange2)" {s()}/>'
            f'<ellipse cx="112" cy="128" rx="88" ry="58" fill="url(#orange)" {s()}/>'
            f'<path d="{scales}" fill="none" stroke="{OUT}" stroke-opacity="0.35" stroke-width="5" stroke-linecap="round"/>'
            f'<path d="M 96,90 C 112,110 112,146 96,166" fill="none" {s(6)}/>'
            f'<path d="M 30,140 L 46,136" fill="none" {s(5)}/>'
            + eye(62, 114, 14) + hl('M 70,88 C 86,80 104,78 120,80', 8, 0.55))


def pajaro():
    return (f'<path d="M 170,146 L 228,124 L 216,156 L 230,178 L 174,184 Z" fill="url(#blue)" {s()}/>'
            + tube('M 110,196 L 104,226 M 142,196 L 148,226', 6, 'url(#orange)', 6)
            + f'<path d="M 62,112 L 24,126 L 62,140 Z" fill="url(#orange)" {s()}/>'
            + f'<path d="M 112,70 C 104,44 126,38 132,64 Z" fill="url(#blue)" {s(7)}/>'
            + f'<path d="M 130,68 C 134,44 156,46 148,72 Z" fill="url(#blue)" {s(7)}/>'
            + f'<circle cx="124" cy="138" r="74" fill="url(#blue)" {s()}/>'
            + '<ellipse cx="108" cy="164" rx="46" ry="34" fill="#EAF7FF" fill-opacity="0.92"/>'
            + f'<path d="M 150,118 C 192,114 206,150 188,178 C 170,198 138,188 134,164 C 130,144 136,122 150,118 Z" fill="url(#wing_b)" {s()}/>'
            + f'<path d="M 158,150 C 170,152 178,160 182,170 M 150,166 C 160,168 168,176 170,184" fill="none" stroke="{OUT}" stroke-opacity="0.35" stroke-width="5" stroke-linecap="round"/>'
            + '<ellipse cx="92" cy="132" rx="11" ry="7" fill="#FF7EB0" fill-opacity="0.65"/>'
            + f'<circle cx="88" cy="110" r="11" fill="{OUT}"/><circle cx="84" cy="106" r="4" fill="#FFFFFF"/>'
            + hl('M 96,82 C 110,74 126,72 140,76', 8, 0.55))


def mano():
    shapes = [
        '<rect x="70" y="112" width="120" height="108" rx="46"/>',
        '<rect x="72" y="42" width="30" height="110" rx="15"/>',
        '<rect x="106" y="26" width="30" height="120" rx="15"/>',
        '<rect x="140" y="36" width="30" height="114" rx="15"/>',
        '<rect x="174" y="62" width="26" height="92" rx="13"/>',
        '<rect x="52" y="114" width="28" height="76" rx="14" transform="rotate(-32 66 188)"/>',
    ]
    return (union(shapes, 'url(#skin)')
            + f'<path d="M 96,180 C 116,194 146,194 168,182" fill="none" stroke="{OUT}" stroke-opacity="0.35" stroke-width="5" stroke-linecap="round"/>'
            + hl('M 120,40 L 120,84', 7, 0.5) + hl('M 86,56 L 86,96', 7, 0.5))


def corona():
    tips = [(36, 84), (82, 104), (128, 50), (174, 104), (220, 84)]
    valleys = [(62, 140), (105, 128), (151, 128), (194, 140)]
    outline = [(48, 180)] + [q for pair in zip(tips, valleys + [None]) for q in pair if q] + [(208, 180)]
    body = pts(*outline)
    # caras a la sombra: de cada punta hacia la derecha (la luz viene de arriba a la izquierda)
    facets = ''.join(f'<rect x="{tx}" y="0" width="{vx - tx}" height="256"/>' for (tx, _), (vx, _) in zip(tips, valleys))
    return (f'<defs><clipPath id="crownbody"><polygon points="{body}"/></clipPath></defs>'
            f'<polygon points="{body}" fill="url(#gold)"/>'
            f'<g clip-path="url(#crownbody)" fill="#D9820F" fill-opacity="0.32">{facets}</g>'
            f'<polygon points="{body}" fill="none" {s()}/>'
            + ''.join(f'<circle cx="{x}" cy="{y - 8}" r="{13 if i % 2 == 0 else 10}" fill="url(#white_b)" {s(6)}/>'
                      for i, (x, y) in enumerate(tips))
            + f'<polygon points="128,98 139,114 128,130 117,114" fill="url(#red_b)" {s(5)}/>'
            + f'<rect x="34" y="166" width="188" height="46" rx="14" fill="url(#gold2)" {s()}/>'
            + f'<ellipse cx="128" cy="189" rx="20" ry="13" fill="url(#red_b)" {s(6)}/>'
            + f'<circle cx="78" cy="189" r="11" fill="url(#blue_b)" {s(6)}/><circle cx="178" cy="189" r="11" fill="url(#blue_b)" {s(6)}/>'
            + '<circle cx="103" cy="189" r="4.5" fill="#FFFFFF"/><circle cx="153" cy="189" r="4.5" fill="#FFFFFF"/>'
            + '<circle cx="121" cy="184" r="4" fill="#FFFFFF" fill-opacity="0.8"/><circle cx="74" cy="185" r="3" fill="#FFFFFF" fill-opacity="0.8"/>'
            + '<circle cx="174" cy="185" r="3" fill="#FFFFFF" fill-opacity="0.8"/>'
            + hl('M 124,76 L 117,104', 5, 0.6) + hl('M 54,177 L 100,177', 5, 0.55))


def paraguas():
    canopy = ('M 26,136 C 32,72 80,34 128,34 C 176,34 224,72 230,136 '
              'Q 204,116 179,136 Q 154,116 128,136 Q 102,116 77,136 Q 52,116 26,136 Z')
    light1 = 'M 128,36 C 100,60 84,96 77,136 Q 102,116 128,136 Z'
    light2 = 'M 128,36 C 156,60 172,96 179,136 Q 204,116 230,136 C 224,72 176,34 128,34 Z'
    return (tube('M 128,128 L 128,200 C 128,228 88,228 88,204', 10, 'url(#brown)')
            + f'<path d="{canopy}" fill="url(#pink)"/>'
            + f'<path d="{light1}" fill="#FFFFFF" fill-opacity="0.35"/><path d="{light2}" fill="#FFFFFF" fill-opacity="0.35"/>'
            + f'<path d="M 128,36 C 100,60 84,96 77,136 M 128,36 L 128,136 M 128,36 C 156,60 172,96 179,136" fill="none" {s(5)}/>'
            + f'<path d="{canopy}" fill="none" {s()}/>'
            + f'<circle cx="128" cy="27" r="8" fill="url(#gold)" {s(5)}/>' + hl('M 56,106 C 64,82 82,62 102,52', 8, 0.6))


def rosa():
    bloom = 'M 76,94 C 70,60 100,40 128,50 C 156,40 186,60 180,94 C 178,130 156,150 128,150 C 100,150 78,130 76,94 Z'
    petals = 'M 128,72 C 108,72 104,98 124,102 C 142,106 152,86 140,78 M 88,92 C 90,120 108,134 128,134 M 168,92 C 166,120 148,134 128,134'
    return (tube('M 128,146 C 124,174 134,200 124,232', 10, 'url(#dgreen)')
            + f'<path d="M 126,188 C 98,172 72,178 60,200 C 86,212 114,206 126,188 Z" fill="url(#green)" {s()}/>'
            + f'<path d="M 130,170 C 154,152 182,156 196,176 C 170,190 144,188 130,170 Z" fill="url(#green)" {s()}/>'
            + f'<path d="{bloom}" fill="url(#red)" {s()}/>' + f'<path d="{petals}" fill="none" {s(6)}/>'
            + hl('M 90,74 C 94,62 104,56 112,54', 7, 0.6))


def arana():
    legs = []
    for sx in (-1, 1):
        for a, b, c in (((112, 118), (64, 94), (40, 124)), ((110, 134), (58, 126), (28, 162)),
                        ((110, 150), (60, 164), (40, 204)), ((116, 166), (78, 198), (70, 234))):
            p = [(128 + sx * (x - 128), y) for x, y in (a, b, c)]
            legs.append(f'M {p[0][0]},{p[0][1]} L {p[1][0]},{p[1][1]} L {p[2][0]},{p[2][1]}')
    return (f'<path d="M 128,0 L 128,66" fill="none" {s(5)}/>'
            + f'<path d="{" ".join(legs)}" fill="none" {s(11)}/>'
            + f'<ellipse cx="128" cy="164" rx="54" ry="58" fill="url(#dpurple)" {s()}/>'
            + '<polygon points="128,142 142,164 128,186 114,164" fill="#B79EF5" fill-opacity="0.85"/>'
            + f'<circle cx="128" cy="100" r="36" fill="url(#dpurple)" {s()}/>'
            + eye(114, 96, 11) + eye(142, 96, 11) + hl('M 92,148 C 94,132 102,122 112,118', 7, 0.35))


def reloj():
    out = (f'<path d="M 84,204 L 64,230 M 172,204 L 192,230" fill="none" {s(12)}/>'
           f'<path d="M 86,42 C 108,22 148,22 170,42" fill="none" {s(10)}/>'
           f'<circle cx="70" cy="70" r="30" fill="url(#gold)" {s()}/><circle cx="186" cy="70" r="30" fill="url(#gold)" {s()}/>'
           f'<circle cx="128" cy="142" r="84" fill="url(#red)" {s()}/>'
           f'<circle cx="128" cy="142" r="64" fill="url(#white_b)" {s(6)}/>')
    for k in range(12):
        a = math.radians(k * 30 - 90)
        if k % 3 == 0:
            out += (f'<path d="M {128 + 48 * math.cos(a):.1f},{142 + 48 * math.sin(a):.1f} '
                    f'L {128 + 57 * math.cos(a):.1f},{142 + 57 * math.sin(a):.1f}" fill="none" {s(6)}/>')
        else:
            out += f'<circle cx="{128 + 53 * math.cos(a):.1f}" cy="{142 + 53 * math.sin(a):.1f}" r="3" fill="{OUT}"/>'
    h, m = math.radians(-150), math.radians(-30)
    out += (f'<path d="M 128,142 L {128 + 30 * math.cos(h):.1f},{142 + 30 * math.sin(h):.1f} M 128,142 '
            f'L {128 + 44 * math.cos(m):.1f},{142 + 44 * math.sin(m):.1f}" fill="none" {s(8)}/>')
    return out + f'<circle cx="128" cy="142" r="8" fill="url(#gold)" {s(4)}/>' + hl('M 62,120 A 70,70 0 0 1 94,76', 9, 0.5)


def trompeta():
    valves = ''.join(f'<rect x="{x}" y="84" width="16" height="34" rx="4" fill="url(#gold2)" {s(6)}/>'
                     f'<rect x="{x - 5}" y="72" width="26" height="14" rx="7" fill="url(#gold)" {s(6)}/>' for x in (80, 106, 132))
    g = (tube('M 84,136 L 84,170 L 150,170 L 150,136', 12, 'url(#gold2)')
         + f'<path d="M 156,108 C 186,104 206,80 220,58 L 220,198 C 206,176 186,152 156,148 Z" fill="url(#gold)" {s()}/>'
         + f'<ellipse cx="222" cy="128" rx="14" ry="70" fill="url(#gold2)" {s()}/>'
         + f'<rect x="28" y="114" width="136" height="26" rx="13" fill="url(#gold)" {s()}/>' + valves
         + f'<path d="M 12,118 L 30,122 L 30,132 L 12,136 Z" fill="url(#gold2)" {s(6)}/>'
         + hl('M 44,121 L 150,121', 6, 0.6) + hl('M 176,110 C 192,104 204,92 212,80', 6, 0.55))
    return f'<g transform="translate(128 128) rotate(-16) scale(0.9) translate(-128 -128)">{g}</g>'


def bandera():
    flag = ('M 68,52 C 104,38 132,68 168,56 C 190,48 208,46 226,52 L 226,148 C 208,142 190,144 168,152 '
            'C 132,164 104,134 68,148 Z')
    return (f'<rect x="34" y="220" width="54" height="16" rx="8" fill="url(#gray)" {s()}/>'
            f'<rect x="52" y="40" width="16" height="190" rx="8" fill="url(#gray)" {s()}/>'
            f'<path d="{flag}" fill="url(#red)" {s()}/>'
            f'<circle cx="60" cy="32" r="13" fill="url(#gold)" {s()}/>' + hl('M 84,74 C 110,64 132,90 162,78', 8, 0.5))


def ancla():
    shapes = [
        ('tube', 'M 106,48 A 22,22 0 1 1 150,48 A 22,22 0 1 1 106,48', 14),
        '<rect x="116" y="62" width="24" height="150" rx="10"/>',
        '<rect x="70" y="84" width="116" height="24" rx="12"/>',
        ('tube', 'M 52,146 C 56,200 96,222 128,222 C 160,222 200,200 204,146', 20),
        '<polygon points="52,118 28,166 76,160"/>',
        '<polygon points="204,118 180,160 228,166"/>',
    ]
    return union(shapes, 'url(#steel)') + hl('M 122,120 L 122,190', 6, 0.5) + hl('M 80,92 L 110,92', 5, 0.5)


def llave():
    bow = ('<path fill-rule="evenodd" d="M 22,128 A 50,50 0 1 0 122,128 A 50,50 0 1 0 22,128 Z '
           'M 54,128 A 18,18 0 1 0 90,128 A 18,18 0 1 0 54,128 Z"/>')
    shapes = [bow, '<rect x="114" y="116" width="114" height="24" rx="8"/>', '<rect x="168" y="134" width="20" height="34" rx="4"/>',
              '<rect x="198" y="134" width="20" height="44" rx="4"/>', '<rect x="108" y="104" width="18" height="48" rx="7"/>']
    g = union(shapes, 'url(#gold)') + hl('M 38,112 A 36,36 0 0 1 62,88', 8, 0.6) + hl('M 136,122 L 214,122', 5, 0.55)
    return f'<g transform="translate(128 128) rotate(-35) scale(0.95) translate(-128 -128)">{g}</g>'


def cohete():
    g = (f'<path d="M 104,176 C 102,204 116,224 128,246 C 140,224 154,204 152,176 Z" fill="url(#flame_b)" {s(7)}/>'
         + '<path d="M 116,178 C 116,196 122,208 128,222 C 134,208 140,196 140,178 Z" fill="#FFF4B8"/>'
         + f'<path d="M 92,120 L 54,172 L 56,200 L 96,178 Z" fill="url(#red)" {s()}/>'
         + f'<path d="M 164,120 L 202,172 L 200,200 L 160,178 Z" fill="url(#red)" {s()}/>'
         + f'<path d="M 128,18 C 170,50 180,112 172,180 L 84,180 C 76,112 86,50 128,18 Z" fill="url(#white)" {s()}/>'
         + f'<path d="M 128,18 C 146,32 158,52 165,76 L 91,76 C 98,52 110,32 128,18 Z" fill="url(#red)" {s()}/>'
         + f'<circle cx="128" cy="118" r="22" fill="url(#blue_b)" {s(7)}/>' + hl('M 116,110 A 13,13 0 0 1 130,100', 5, 0.85)
         + f'<rect x="88" y="168" width="80" height="16" rx="7" fill="url(#gray)" {s()}/>'
         + hl('M 102,92 C 98,112 98,140 100,160', 8, 0.7))
    return f'<g transform="translate(128 128) rotate(42) scale(0.84) translate(-128 -134)">{g}</g>'


def diamante():
    c1, c2, c3, c5 = '#E8FDFF', '#9BEFFF', '#5ED8F5', '#1E8FC6'
    facets = [(((28, 112), (74, 70), (100, 112)), c2), (((74, 70), (182, 70), (156, 112), (100, 112)), c1),
              (((182, 70), (228, 112), (156, 112)), c3), (((28, 112), (100, 112), (128, 226)), c3),
              (((100, 112), (156, 112), (128, 226)), c2), (((156, 112), (228, 112), (128, 226)), c5)]
    out = ''.join(f'<polygon points="{pts(*p)}" fill="{c}"/>' for p, c in facets)
    out += (f'<path d="M 28,112 L 228,112 M 100,112 L 74,70 M 156,112 L 182,70 M 100,112 L 128,226 M 156,112 L 128,226" '
            f'fill="none" stroke="{OUT}" stroke-opacity="0.4" stroke-width="4" stroke-linejoin="round"/>')
    out += f'<polygon points="{pts((74, 70), (182, 70), (228, 112), (128, 226), (28, 112))}" fill="none" {s()}/>'
    return out + sparkle(204, 52, 20) + sparkle(56, 170, 10) + hl('M 92,80 L 118,80', 6, 0.8)


def barco():
    water = 'M 14,214 Q 38,198 62,214 T 110,214 T 158,214 T 206,214 T 242,208 L 242,240 L 14,240 Z'
    hull = 'M 34,168 L 222,168 C 212,200 188,214 162,214 L 94,214 C 68,214 44,200 34,168 Z'
    return (f'<rect x="121" y="26" width="10" height="146" rx="4" fill="url(#brown)" {s(6)}/>'
            + f'<path d="M 138,38 C 172,76 198,120 208,158 L 138,158 Z" fill="url(#white)" {s()}/>'
            + f'<path d="M 114,56 C 92,88 76,124 66,158 L 114,158 Z" fill="url(#cream)" {s()}/>'
            + f'<polygon points="131,26 162,34 131,44" fill="url(#pink_b)" {s(5)}/>'
            + f'<path d="{hull}" fill="url(#red_b)" {s()}/>'
            + '<path d="M 48,182 L 208,182" stroke="#FFFFFF" stroke-opacity="0.85" stroke-width="6" stroke-linecap="round"/>'
            + f'<path d="{water}" fill="url(#blue_b)" {s()}/>')


def rayo():
    return (f'<polygon points="152,16 64,138 118,138 94,240 196,102 140,102 180,16" fill="url(#yellow)" {s()}/>'
            + hl('M 146,34 L 96,118', 8, 0.65))


def gota():
    d = 'M 128,22 C 152,64 200,112 200,156 C 200,198 168,230 128,230 C 88,230 56,198 56,156 C 56,112 104,64 128,22 Z'
    return (f'<path d="{d}" fill="url(#blue)" {s()}/>' + hl('M 88,170 C 84,142 96,116 112,98', 12, 0.65)
            + '<circle cx="96" cy="194" r="7" fill="#FFFFFF" fill-opacity="0.65"/>')


def castillo():
    stone = ['<rect x="34" y="98" width="56" height="128"/>', '<rect x="166" y="98" width="56" height="128"/>',
             '<rect x="82" y="124" width="92" height="102"/>', '<rect x="82" y="106" width="20" height="26"/>',
             '<rect x="118" y="106" width="20" height="26"/>', '<rect x="154" y="106" width="20" height="26"/>',
             '<rect x="24" y="212" width="208" height="22" rx="6"/>']
    out = union(stone, 'url(#lilac)')
    out += ('<path d="M 42,134 L 62,134 M 66,176 L 84,176 M 172,142 L 192,142 M 188,186 L 214,186 M 92,152 L 108,152 '
            'M 150,196 L 166,196" stroke="#8D7FC9" stroke-width="4" stroke-linecap="round"/>')
    for x in (62, 194):
        out += (f'<polygon points="{x - 36},102 {x},30 {x + 36},102" fill="url(#purple)" {s()}/>'
                f'<path d="M {x},30 L {x},12" fill="none" {s(5)}/><polygon points="{x},8 {x + 22},16 {x},24" fill="url(#gold)" {s(4)}/>'
                f'<path d="M {x - 8},164 L {x - 8},150 A 8,8 0 0 1 {x + 8},150 L {x + 8},164 Z" fill="#3B2C6B" {s(4)}/>')
    out += f'<path d="M 106,226 L 106,186 A 22,22 0 0 1 150,186 L 150,226 Z" fill="#3B2C6B" {s(6)}/>'
    return out + '<path d="M 128,168 L 128,222" stroke="#7C68C2" stroke-width="4"/>' + hl('M 44,108 L 44,150', 6, 0.6)


def nube():
    shapes = ['<circle cx="82" cy="148" r="44"/>', '<circle cx="126" cy="112" r="56"/>', '<circle cx="176" cy="136" r="46"/>',
              '<rect x="38" y="140" width="184" height="56" rx="28"/>']
    return (union(shapes, 'url(#white)')
            + '<path d="M 62,184 C 100,192 160,192 202,182" fill="none" stroke="#C3D0EE" stroke-width="10" stroke-linecap="round"/>')


def trofeo():
    return (tube('M 80,68 C 34,64 34,128 90,132', 11, 'url(#gold2)') + tube('M 176,68 C 222,64 222,128 166,132', 11, 'url(#gold2)')
            + f'<path d="M 70,42 L 186,42 C 186,118 166,150 128,156 C 90,150 70,118 70,42 Z" fill="url(#gold)" {s()}/>'
            + f'<rect x="60" y="30" width="136" height="20" rx="10" fill="url(#gold2)" {s()}/>'
            + f'<rect x="114" y="150" width="28" height="34" rx="6" fill="url(#gold2)" {s()}/>'
            + f'<rect x="84" y="178" width="88" height="20" rx="7" fill="url(#gold)" {s()}/>'
            + f'<rect x="64" y="196" width="128" height="34" rx="9" fill="url(#brown)" {s()}/>'
            + f'<rect x="104" y="206" width="48" height="14" rx="4" fill="url(#gold)" {s(4)}/>'
            + f'<polygon points="{star_pts(128, 94, 24, 11)}" fill="#FFF4C2" {s(5)}/>' + hl('M 88,60 C 88,92 96,116 108,132', 9, 0.55))


def escudo():
    d = 'M128,26 C 160,42 190,48 214,48 C 214,140 184,196 128,230 C 72,196 42,140 42,48 C 66,48 96,42 128,26 Z'
    right = 'M128,26 C 160,42 190,48 214,48 C 214,140 184,196 128,230 Z'
    return (f'<path d="{d}" fill="url(#blue)"/><path d="{right}" fill="url(#red)"/>'
            + f'<path d="M 128,30 L 128,226" fill="none" {s(5)}/>'
            + f'<path d="{d}" fill="none" stroke="url(#gold)" stroke-width="11" transform="translate(128 124) scale(0.8) translate(-128 -124)"/>'
            + f'<path d="{d}" fill="none" {s()}/>' + f'<circle cx="128" cy="118" r="20" fill="url(#gold_b)" {s(6)}/>'
            + hl('M 60,66 C 60,110 72,146 94,176', 8, 0.45))


def helado():
    cone = '78,138 178,138 128,238'
    waffle = ''.join(f'<path d="M {x},130 L {x + 100},240 M {x + 100},130 L {x},240"/>' for x in range(20, 240, 24))
    scoop = ('M 70,134 C 64,100 92,80 128,80 C 164,80 192,100 186,134 C 178,148 166,134 158,144 C 148,156 138,140 128,150 '
             'C 118,158 110,142 100,148 C 88,156 80,142 70,134 Z')
    sprinkles = ''.join(f'<rect x="{x - 6}" y="{y - 2.5}" width="12" height="5" rx="2.5" fill="{c}" transform="rotate({r} {x} {y})"/>'
                        for x, y, r, c in ((112, 70, 30, '#2FB8FF'), (142, 92, -20, '#FF3E8E'), (118, 102, 60, '#FFC53D'),
                                           (98, 86, -40, '#33A852'), (150, 66, 70, '#9B6BFF')))
    return (f'<defs><clipPath id="cone"><polygon points="{cone}"/></clipPath></defs>'
            + f'<polygon points="{cone}" fill="url(#tan)"/>'
            + f'<g clip-path="url(#cone)" stroke="#B97838" stroke-width="5" stroke-linecap="round">{waffle}</g>'
            + f'<polygon points="{cone}" fill="none" {s()}/>'
            + f'<path d="{scoop}" fill="url(#pink)" {s()}/>'
            + f'<circle cx="128" cy="82" r="40" fill="url(#cream)" {s()}/>' + sprinkles
            + f'<path d="M 148,28 C 150,16 158,10 168,8" fill="none" {s(5)}/>'
            + f'<circle cx="148" cy="40" r="14" fill="url(#red_b)" {s(6)}/>' + hl('M 104,62 A 28,28 0 0 1 118,52', 6, 0.9))


def pastel():
    frosting = ('M 46,138 C 46,126 56,118 68,118 L 188,118 C 200,118 210,126 210,138 L 210,148 C 204,160 196,152 192,162 '
                'C 188,174 176,168 174,154 C 170,142 160,160 152,152 C 146,146 140,168 130,162 C 122,156 118,142 110,152 '
                'C 102,162 96,148 90,152 C 82,158 78,172 70,162 C 64,154 54,160 46,150 Z')
    out = (f'<ellipse cx="128" cy="216" rx="104" ry="16" fill="url(#gray_b)" {s()}/>'
           f'<rect x="46" y="122" width="164" height="92" rx="14" fill="url(#cream)" {s()}/>'
           '<rect x="50" y="170" width="156" height="12" fill="#FF8DBA"/>'
           f'<path d="{frosting}" fill="url(#pink)" {s()}/>')
    for x, y, c in ((86, 74, 'url(#blue_b)'), (128, 66, 'url(#gold_b)'), (170, 74, 'url(#green_b)')):
        out += (f'<rect x="{x - 8}" y="{y}" width="16" height="{120 - y}" rx="4" fill="{c}" {s(6)}/>'
                f'<path d="M {x},{y - 34} C {x + 10},{y - 20} {x + 10},{y - 6} {x},{y - 4} C {x - 10},{y - 6} {x - 10},{y - 20} {x},{y - 34} Z" '
                f'fill="url(#flame_b)" {s(5)}/>')
    dots = ''.join(f'<circle cx="{x}" cy="{y}" r="4" fill="{c}"/>' for x, y, c in
                   ((76, 196, '#2FB8FF'), (104, 202, '#FFC53D'), (140, 196, '#9B6BFF'), (172, 202, '#33A852'), (194, 192, '#FF3E8E')))
    return out + dots + hl('M 60,130 L 96,124', 6, 0.6)


def hoja():
    leaf = 'M 46,210 C 34,120 96,44 214,40 C 222,156 142,222 46,210 Z'
    veins = ('M 54,202 C 104,150 150,98 202,52 M 92,162 L 84,126 M 92,162 L 130,170 M 124,128 L 122,92 M 124,128 L 162,132 '
             'M 156,96 L 158,66 M 156,96 L 188,96')
    return (tube('M 52,206 L 28,234', 9, 'url(#dgreen)') + f'<path d="{leaf}" fill="url(#green)" {s()}/>'
            + f'<path d="{veins}" fill="none" stroke="#1C7445" stroke-width="6" stroke-linecap="round"/>'
            + hl('M 66,170 C 66,128 96,90 136,70', 7, 0.45))


def fuego():
    outer = ('M 128,238 C 72,238 44,198 48,158 C 52,118 84,98 92,56 C 112,76 118,96 116,116 C 130,96 148,64 140,22 '
             'C 186,52 214,108 212,158 C 210,206 180,238 128,238 Z')
    mid = ('M 128,230 C 96,230 80,206 84,182 C 88,158 108,146 112,124 C 126,138 130,156 126,170 C 142,160 150,140 148,120 '
           'C 170,140 178,168 174,192 C 170,216 152,230 128,230 Z')
    inner = ('M 128,226 C 110,226 102,212 106,198 C 110,184 122,178 124,166 C 136,176 140,188 138,196 C 146,192 150,184 150,176 '
             'C 160,188 160,204 156,212 C 150,222 140,226 128,226 Z')
    return f'<path d="{outer}" fill="url(#fire1)" {s()}/><path d="{mid}" fill="url(#fire2)"/><path d="{inner}" fill="#FFF6C4"/>'


def huella():
    pad = ('M 128,124 C 160,124 194,150 196,182 C 198,206 176,216 158,210 C 146,206 138,200 128,200 C 118,200 110,206 98,210 '
           'C 80,216 58,206 60,182 C 62,150 96,124 128,124 Z')
    toes = ''.join(f'<ellipse cx="{x}" cy="{y}" rx="{rx}" ry="{ry}" transform="rotate({r} {x} {y})" fill="url(#paw)" {s()}/>'
                   f'<ellipse cx="{x - 6}" cy="{y - 10}" rx="6" ry="9" transform="rotate({r} {x} {y})" fill="#FFFFFF" fill-opacity="0.45"/>'
                   for x, y, rx, ry, r in ((64, 116, 22, 28, -25), (104, 70, 23, 30, -10), (152, 70, 23, 30, 10), (192, 116, 22, 28, 25)))
    return f'<path d="{pad}" fill="url(#paw)" {s()}/>' + toes + hl('M 90,150 C 100,138 114,132 126,132', 8, 0.5)


def copo():
    lines = []
    for k in range(6):
        a = math.radians(-90 + k * 60)
        lines.append(f'M 128,128 L {128 + 100 * math.cos(a):.1f},{128 + 100 * math.sin(a):.1f}')
        for dist, L in ((48, 28), (78, 20)):
            px, py = 128 + dist * math.cos(a), 128 + dist * math.sin(a)
            for side in (-1, 1):
                b = a + side * math.radians(45)
                lines.append(f'M {px:.1f},{py:.1f} L {px + L * math.cos(b):.1f},{py + L * math.sin(b):.1f}')
    d = ' '.join(lines)
    return (f'<path d="{d}" fill="none" stroke="{OUT}" stroke-width="26" stroke-linecap="round" stroke-linejoin="round"/>'
            + f'<circle cx="128" cy="128" r="25" fill="{OUT}"/>'
            + f'<path d="{d}" fill="none" stroke="url(#cyan)" stroke-width="12" stroke-linecap="round" stroke-linejoin="round"/>'
            + '<circle cx="128" cy="128" r="18" fill="url(#cyan)"/><circle cx="128" cy="128" r="7" fill="#FFFFFF" fill-opacity="0.8"/>')


def medalla():
    return (f'<polygon points="204,18 160,18 116,128 152,140" fill="url(#red)" {s()}/>'
            + f'<polygon points="52,18 96,18 140,128 104,140" fill="url(#blue)" {s()}/>'
            + '<path d="M 74,24 L 120,130" stroke="#FFFFFF" stroke-opacity="0.7" stroke-width="5"/>'
            + f'<circle cx="128" cy="170" r="60" fill="url(#gold)" {s()}/>'
            + f'<circle cx="128" cy="170" r="43" fill="url(#gold2_b)" {s(5)}/>'
            + f'<polygon points="{star_pts(128, 173, 28, 12)}" fill="#FFF3B5" {s(5)}/>' + hl('M 84,152 A 46,46 0 0 1 108,124', 8, 0.6))


def foco():
    glass = ('M 128,24 C 180,24 210,64 210,104 C 210,140 186,156 172,176 L 172,188 L 84,188 L 84,176 C 70,156 46,140 46,104 '
             'C 46,64 76,24 128,24 Z')
    return (f'<path d="{glass}" fill="url(#yellow)" {s()}/>'
            + '<path d="M 108,176 L 108,140 L 118,126 L 128,140 L 138,126 L 148,140 L 148,176" fill="none" stroke="#E58A00" stroke-width="6" stroke-linejoin="round" stroke-linecap="round"/>'
            + f'<rect x="88" y="182" width="80" height="16" rx="6" fill="url(#gray)" {s()}/>'
            + f'<rect x="94" y="196" width="68" height="14" rx="6" fill="url(#gray)" {s()}/>'
            + f'<path d="M 108,210 L 148,210 L 138,230 L 118,230 Z" fill="#5A6385" {s(6)}/>'
            + hl('M 80,104 C 80,78 96,58 118,50', 11, 0.75))


def mano_lado() -> str:  # mano de lado con los dedos juntos, apuntando hacia arriba desde la muñeca (0,0); pulgar a la izquierda
    shapes = ['<rect x="-30" y="-152" width="60" height="152" rx="30"/>', ('tube', 'M -22,-46 C -40,-56 -50,-74 -48,-92', 20)]
    seps = ''.join(f'<path d="M {x},-140 L {x},-104" stroke="{OUT}" stroke-opacity="0.3" stroke-width="4" stroke-linecap="round"/>'
                   for x in (-10, 5, 18))
    return union(shapes, 'url(#gold_b)') + seps + hl('M -14,-126 L -14,-70', 7, 0.6)  # dorada, como el emoji: se ve más


def aplauso():  # reacción: dos manos que se juntan por las puntas de los dedos, con rayitas de golpe alrededor
    cx, cy = 128, 84  # donde chocan las manos
    lines = ' '.join(f'M {cx + 58 * math.cos(math.radians(a)):.1f},{cy + 58 * math.sin(math.radians(a)):.1f} '
                     f'L {cx + 82 * math.cos(math.radians(a)):.1f},{cy + 82 * math.sin(math.radians(a)):.1f}'
                     for a in (-168, -132, -48, -12))
    return (f'<path d="{lines}" fill="none" {s(10)}/>'
            + f'<g transform="translate(160 232) scale(-1 1) rotate(16)">{mano_lado()}</g>'
            + f'<g transform="translate(96 232) rotate(16)">{mano_lado()}</g>'
            + sparkle(128, 22, 14, '#FFE36E', 4))


LOTERIA = [  # (archivo, dibujo), en el orden de Bingo.DECK
    ('sol', sol), ('luna', luna), ('estrella', estrella), ('corazon', corazon), ('campana', campana), ('mundo', mundo),
    ('pino', pino), ('pescado', pescado), ('pajaro', pajaro), ('mano', mano), ('corona', corona), ('paraguas', paraguas),
    ('rosa', rosa), ('arana', arana), ('reloj', reloj), ('musico', trompeta), ('bandera', bandera), ('ancla', ancla),
    ('llave', llave), ('cohete', cohete), ('diamante', diamante), ('barco', barco), ('rayo', rayo), ('gota', gota),
    ('castillo', castillo), ('nube', nube), ('trofeo', trofeo), ('escudo', escudo), ('helado', helado), ('pastel', pastel),
    ('hoja', hoja), ('fuego', fuego), ('huella', huella), ('copo', copo), ('medalla', medalla), ('foco', foco),
]


# ---------------------------------------------------------------- sellos de los marcadores (sin contorno oscuro)

def shade(c: str, f: float) -> str:  # f < 0 oscurece, f > 0 aclara
    r, g, b = (int(c[i:i + 2], 16) for i in (1, 3, 5))
    r, g, b = ((int(v * (1 + f)) for v in (r, g, b)) if f < 0 else (int(v + (255 - v) * f) for v in (r, g, b)))
    return f'#{r:02X}{g:02X}{b:02X}'


SHEEN = ('<defs><filter id="soft" x="-50%" y="-50%" width="200%" height="200%"><feGaussianBlur stdDeviation="5"/></filter></defs>'
         '<ellipse cx="94" cy="82" rx="44" ry="22" transform="rotate(-35 94 82)" fill="#FFFFFF" fill-opacity="0.45" filter="url(#soft)"/>')


def ink(c: str, whole: bool = False) -> str:  # tinta: más clara en el centro y más oscura en el borde, donde se acumula
    # whole: un solo degradado para todo el sello (si está hecho de varias formas), no uno por forma
    where = 'gradientUnits="userSpaceOnUse" cx="118" cy="108" r="158"' if whole else 'cx="0.46" cy="0.42" r="0.62"'
    return (f'<defs><radialGradient id="ink" {where}><stop offset="0" stop-color="{shade(c, 0.28)}"/>'
            f'<stop offset="0.72" stop-color="{c}"/><stop offset="1" stop-color="{shade(c, -0.22)}"/></radialGradient></defs>')


def blob(shapes, c: str, w: float = 10) -> str:
    """Formas de tinta con un solo borde por fuera, sin costuras entre ellas (como union, pero con el borde del color
    del sello). Una forma es una etiqueta sin relleno ni trazo, o ('tube', d, ancho) para un trazo grueso."""
    rim = shade(c, -0.3)
    back, front = [], []
    for sh in shapes:
        if isinstance(sh, tuple):
            _, d, width = sh
            back.append(f'<path d="{d}" fill="none" stroke="{rim}" stroke-width="{width + w}" stroke-linecap="round" stroke-linejoin="round"/>')
            front.append(f'<path d="{d}" fill="none" stroke="url(#ink)" stroke-width="{width}" stroke-linecap="round" stroke-linejoin="round"/>')
        else:
            back.append(sh.replace('/>', f' fill="{rim}" stroke="{rim}" stroke-width="{w}" stroke-linejoin="round"/>'))
            front.append(sh.replace('/>', ' fill="url(#ink)"/>'))
    return ink(c, True) + ''.join(back) + ''.join(front)


def sello_punto(c: str) -> str:
    ps = []
    for i in range(120):  # borde un poco irregular, como la tinta de un marcador de verdad
        t = 2 * math.pi * i / 120
        r = 113 + 1.2 * math.sin(5 * t + 0.6) + 0.8 * math.sin(9 * t + 1.9)
        ps.append((128 + r * math.cos(t), 128 + r * math.sin(t)))
    specks = ''.join(f'<circle cx="{128 + d * math.cos(math.radians(a)):.1f}" cy="{128 + d * math.sin(math.radians(a)):.1f}" r="{r}" fill="{shade(c, -0.1)}"/>'
                     for a, d, r in ((-28, 122, 6), (-12, 124, 3.5), (152, 121, 5), (110, 123, 3)))
    return (ink(c) + f'<polygon points="{pts(*ps)}" fill="url(#ink)" stroke="{shade(c, -0.3)}" stroke-width="5" stroke-linejoin="round"/>'
            + specks + SHEEN)


def sello_estrella(c: str) -> str:
    return (ink(c) + f'<polygon points="{star_pts(128, 136, 118, 62)}" fill="url(#ink)" stroke="{shade(c, -0.3)}" stroke-width="12" stroke-linejoin="round"/>'
            + f'<polygon points="{star_pts(128, 136, 70, 36)}" fill="#FFFFFF" fill-opacity="0.18"/>' + SHEEN)


def sello_corazon(c: str) -> str:
    d = 'M128,238 C 42,178 8,126 26,80 C 44,34 102,30 128,76 C 154,30 212,34 230,80 C 248,126 214,178 128,238 Z'
    return ink(c) + f'<path d="{d}" fill="url(#ink)" stroke="{shade(c, -0.3)}" stroke-width="10" stroke-linejoin="round"/>' + SHEEN


def sello_diamante(c: str) -> str:
    quads = [(((10, 128), (128, 10), (128, 58), (58, 128)), '#BFF7FF'), (((128, 10), (246, 128), (198, 128), (128, 58)), '#7FE6FF'),
             (((246, 128), (128, 246), (128, 198), (198, 128)), '#2FB4E0'), (((128, 246), (10, 128), (58, 128), (128, 198)), '#55CDEE')]
    out = ('<defs><linearGradient id="table" x1="0" y1="0" x2="1" y2="1"><stop offset="0" stop-color="#F2FEFF"/>'
           '<stop offset="1" stop-color="#8FE9FF"/></linearGradient></defs>')
    out += ''.join(f'<polygon points="{pts(*p)}" fill="{col}"/>' for p, col in quads)
    out += '<polygon points="128,58 198,128 128,198 58,128" fill="url(#table)"/>'
    out += ('<path d="M 128,10 L 128,58 M 246,128 L 198,128 M 128,246 L 128,198 M 10,128 L 58,128 M 128,58 L 198,128 L 128,198 L 58,128 Z" '
            'fill="none" stroke="#FFFFFF" stroke-opacity="0.6" stroke-width="3" stroke-linejoin="round"/>')
    out += f'<polygon points="128,10 246,128 128,246 10,128" fill="none" stroke="{shade(c, -0.45)}" stroke-width="8" stroke-linejoin="round"/>'
    return out + sparkle(184, 70, 16, '#FFFFFF', 0)


def sello_galaxia(c: str) -> str:
    stars = ''.join(f'<circle cx="{128 + d * math.cos(math.radians(a)):.1f}" cy="{128 + d * math.sin(math.radians(a)):.1f}" r="{r}" fill="#FFFFFF" fill-opacity="{o}"/>'
                    for a, d, r, o in ((-150, 96, 3, 0.9), (-110, 70, 2, 0.7), (-60, 100, 2.5, 0.85), (-20, 78, 2, 0.6), (20, 104, 3, 0.9),
                                       (60, 88, 2, 0.7), (100, 100, 2.5, 0.8), (140, 74, 2, 0.6), (180, 100, 2.5, 0.85), (210, 60, 2, 0.5),
                                       (250, 92, 2, 0.6), (300, 52, 1.5, 0.5), (35, 44, 1.5, 0.45)))
    return ('<defs><clipPath id="gal"><circle cx="128" cy="128" r="120"/></clipPath>'
            '<radialGradient id="space" cx="0.5" cy="0.5" r="0.5"><stop offset="0" stop-color="#3B1C8E"/><stop offset="0.65" stop-color="#26105E"/>'
            '<stop offset="1" stop-color="#120A38"/></radialGradient>'
            '<filter id="neb" x="-50%" y="-50%" width="200%" height="200%"><feGaussianBlur stdDeviation="13"/></filter>'
            '<filter id="arm" x="-50%" y="-50%" width="200%" height="200%"><feGaussianBlur stdDeviation="4"/></filter></defs>'
            '<g clip-path="url(#gal)"><circle cx="128" cy="128" r="120" fill="url(#space)"/>'
            '<ellipse cx="150" cy="190" rx="70" ry="30" transform="rotate(-25 150 190)" fill="#FF4FB0" fill-opacity="0.65" filter="url(#neb)"/>'
            '<ellipse cx="96" cy="62" rx="66" ry="28" transform="rotate(-25 96 62)" fill="#3FD0FF" fill-opacity="0.6" filter="url(#neb)"/>'
            '<ellipse cx="44" cy="150" rx="40" ry="26" transform="rotate(-60 44 150)" fill="#9B6BFF" fill-opacity="0.8" filter="url(#neb)"/>'
            '<ellipse cx="212" cy="104" rx="40" ry="24" transform="rotate(-60 212 104)" fill="#9B6BFF" fill-opacity="0.8" filter="url(#neb)"/>'
            '<path d="M 60,104 C 76,52 150,40 190,76 M 196,152 C 180,204 106,216 66,180" fill="none" stroke="#E9DDFF" stroke-opacity="0.45" '
            'stroke-width="9" stroke-linecap="round" filter="url(#arm)"/>' + stars + '</g>'
            '<circle cx="128" cy="128" r="118" fill="none" stroke="#C9B6FF" stroke-opacity="0.85" stroke-width="5"/>'
            + sparkle(70, 76, 14, '#FFFFFF', 0) + sparkle(196, 182, 10, '#FFFFFF', 0))


def sello_corona(c: str) -> str:
    tips = [(18, 64), (72, 84), (128, 26), (184, 84), (238, 64)]
    valleys = [(46, 114), (100, 106), (156, 106), (210, 114)]
    outline = [(34, 228)] + [q for pair in zip(tips, valleys + [None]) for q in pair if q] + [(222, 228)]
    body = pts(*outline)
    rim = shade(c, -0.3)
    return (ink(c) + f'<defs><clipPath id="cb"><polygon points="{body}"/></clipPath></defs>'
            + f'<polygon points="{body}" fill="url(#ink)"/>'
            + f'<g clip-path="url(#cb)"><rect x="0" y="182" width="256" height="60" fill="{shade(c, -0.18)}"/>'
            + '<path d="M 20,184 L 236,184" stroke="#FFFFFF" stroke-opacity="0.55" stroke-width="5"/>'
            + '<ellipse cx="84" cy="140" rx="40" ry="20" transform="rotate(-35 84 140)" fill="#FFFFFF" fill-opacity="0.4" filter="url(#soft)"/></g>'
            + SHEEN.split('<ellipse')[0]
            + f'<polygon points="{body}" fill="none" stroke="{rim}" stroke-width="10" stroke-linejoin="round"/>'
            + ''.join(f'<circle cx="{x}" cy="{y - 4}" r="{14 if x == 128 else 11}" fill="url(#white_b)" stroke="{rim}" stroke-width="5"/>' for x, y in tips)
            + f'<ellipse cx="128" cy="207" rx="15" ry="10" fill="url(#red_b)" stroke="{rim}" stroke-width="4"/>'
            + f'<circle cx="76" cy="207" r="8" fill="url(#blue_b)" stroke="{rim}" stroke-width="4"/>'
            + f'<circle cx="180" cy="207" r="8" fill="url(#blue_b)" stroke="{rim}" stroke-width="4"/>')


def sello_flor(c: str) -> str:  # cinco pétalos y el centro claro, donde va el número
    petals = [f'<circle cx="{128 + 66 * math.cos(math.radians(-90 + k * 72)):.1f}" cy="{128 + 66 * math.sin(math.radians(-90 + k * 72)):.1f}" r="52"/>'
              for k in range(5)]
    return (blob(petals, c) + f'<circle cx="128" cy="128" r="52" fill="{shade(c, 0.6)}" stroke="{shade(c, -0.3)}" stroke-width="6"/>'
            + SHEEN)


def sello_trebol(c: str) -> str:  # trébol de cuatro hojas con su tallo
    turns = (45, 135, 225, 315)
    leaves = [f'<path d="{HEART}" transform="translate(128 120) rotate({a}) translate(0 -8) scale(0.47) translate(-128 -220)"/>' for a in turns]
    veins = ''.join(f'<path d="M 128,120 L {128 + 62 * math.sin(math.radians(a)):.1f},{120 - 62 * math.cos(math.radians(a)):.1f}" '
                    f'stroke="{shade(c, 0.45)}" stroke-opacity="0.7" stroke-width="5" stroke-linecap="round"/>' for a in turns)
    return blob([('tube', 'M 128,150 C 130,190 140,214 160,240', 16), '<circle cx="128" cy="120" r="22"/>'] + leaves, c) + veins + SHEEN


def sello_luna(c: str) -> str:  # luna llena: el punto de tinta con sus cráteres
    craters = ''.join(f'<circle cx="{x}" cy="{y}" r="{r}" fill="{shade(c, -0.16)}" fill-opacity="0.55"/>'
                      for x, y, r in ((84, 150, 20), (160, 186, 14), (176, 96, 11), (110, 202, 8), (196, 146, 7)))
    return sello_punto(c).replace(SHEEN, '') + craters + SHEEN


def sello_rayo(c: str) -> str:  # rayo ancho, para que el número quepa dentro
    bolt = '<polygon points="160,4 46,140 112,140 80,252 214,100 148,100 196,4"/>'
    return blob([bolt], c, 12) + SHEEN


def sello_burbuja(c: str) -> str:  # pompa de jabón: clara por dentro, borde de color con reflejos de arcoíris
    return (f'<defs><radialGradient id="pompa" cx="0.5" cy="0.5" r="0.5"><stop offset="0" stop-color="{shade(c, 0.75)}" stop-opacity="0.55"/>'
            f'<stop offset="0.7" stop-color="{shade(c, 0.35)}" stop-opacity="0.75"/><stop offset="1" stop-color="{c}"/></radialGradient>'
            '<filter id="iris" x="-50%" y="-50%" width="200%" height="200%"><feGaussianBlur stdDeviation="6"/></filter></defs>'
            '<circle cx="128" cy="128" r="114" fill="url(#pompa)"/>'
            '<path d="M 60,210 A 114,114 0 0 0 196,224" fill="none" stroke="#FF8FD0" stroke-opacity="0.7" stroke-width="12" filter="url(#iris)"/>'
            '<path d="M 230,90 A 114,114 0 0 1 236,160" fill="none" stroke="#B8FF9E" stroke-opacity="0.7" stroke-width="12" filter="url(#iris)"/>'
            f'<circle cx="128" cy="128" r="114" fill="none" stroke="{shade(c, -0.25)}" stroke-width="6"/>'
            '<path d="M 52,110 A 80,80 0 0 1 112,48" fill="none" stroke="#FFFFFF" stroke-opacity="0.9" stroke-width="14" stroke-linecap="round"/>'
            '<circle cx="62" cy="140" r="8" fill="#FFFFFF" fill-opacity="0.85"/>')


def sello_huella(c: str) -> str:  # huella: la almohadilla en el centro (ahí va el número) y cuatro dedos
    pad = ('<path d="M 128,96 C 164,96 202,124 204,160 C 206,188 182,200 162,193 C 148,188 140,182 128,182 C 116,182 108,188 94,193 '
           'C 74,200 50,188 52,160 C 54,124 92,96 128,96 Z"/>')
    toes = [f'<ellipse cx="{x}" cy="{y}" rx="{rx}" ry="{ry}" transform="rotate({r} {x} {y})"/>'
            for x, y, rx, ry, r in ((46, 96, 23, 29, -25), (94, 44, 24, 31, -10), (162, 44, 24, 31, 10), (210, 96, 23, 29, 25))]
    return blob([pad] + toes, c) + SHEEN


def sello_arcoiris(c: str) -> str:  # anillos del arcoíris y el centro claro, donde va el número
    rings = ''.join(f'<circle cx="128" cy="128" r="{r}" fill="{col}"/>' for r, col in
                    ((118, '#E8455A'), (108, '#FF8A3D'), (98, '#FFD23F'), (88, '#4CC47A'), (78, '#3FA2F0'), (68, '#8E6BEA')))
    return (rings + f'<circle cx="128" cy="128" r="58" fill="{shade(c, 0.72)}"/>'
            + '<circle cx="128" cy="128" r="118" fill="none" stroke="#20183F" stroke-opacity="0.25" stroke-width="4"/>' + SHEEN)


def sello_copo(c: str) -> str:  # copo de nieve grueso con el centro grande, donde va el número
    arms = []
    for k in range(6):
        a = math.radians(-90 + k * 60)
        arms.append(('tube', f'M 128,128 L {128 + 98 * math.cos(a):.1f},{128 + 98 * math.sin(a):.1f}', 30))
        px, py = 128 + 72 * math.cos(a), 128 + 72 * math.sin(a)
        for side in (-1, 1):
            b = a + side * math.radians(50)
            arms.append(('tube', f'M {px:.1f},{py:.1f} L {px + 30 * math.cos(b):.1f},{py + 30 * math.sin(b):.1f}', 18))
    return blob(arms + ['<circle cx="128" cy="128" r="58"/>'], c) + f'<circle cx="128" cy="128" r="46" fill="{shade(c, 0.5)}" fill-opacity="0.6"/>' + SHEEN


def sello_aurora(c: str) -> str:  # noche azul con cintas de aurora (menta, turquesa, violeta) y estrellas
    sky = ('<defs><radialGradient id="noche" cx="0.5" cy="0.42" r="0.62"><stop offset="0" stop-color="#2E55B0"/>'
           '<stop offset="1" stop-color="#0E1A4E"/></radialGradient><clipPath id="disco"><circle cx="128" cy="128" r="116"/></clipPath>'
           '<filter id="velo" x="-30%" y="-30%" width="160%" height="160%"><feGaussianBlur stdDeviation="7"/></filter></defs>')
    ribbons = ''.join(f'<path d="{d}" fill="none" stroke="{col}" stroke-opacity="{o}" stroke-width="{w}" stroke-linecap="round" filter="url(#velo)"/>'
                      for d, col, o, w in (('M -10,96 C 50,42 110,124 170,72 S 250,62 270,42', '#7DFFC8', 0.8, 28),
                                           ('M -10,138 C 60,96 120,166 180,118 S 250,106 270,90', '#3FE0E8', 0.5, 20),
                                           ('M -10,184 C 50,156 120,206 180,166 S 250,156 270,146', '#B48CFF', 0.65, 26)))
    stars = ''.join(f'<circle cx="{x}" cy="{y}" r="{r}" fill="#FFFFFF" fill-opacity="{o}"/>'
                    for x, y, r, o in ((60, 58, 3, 0.9), (192, 44, 2.5, 0.8), (212, 194, 3, 0.85), (66, 206, 2, 0.7),
                                       (128, 26, 2, 0.6), (36, 146, 2, 0.6), (224, 124, 2, 0.7), (150, 222, 2, 0.6)))
    return (sky + '<g clip-path="url(#disco)"><circle cx="128" cy="128" r="116" fill="url(#noche)"/>' + ribbons + stars + '</g>'
            + f'<circle cx="128" cy="128" r="116" fill="none" stroke="{shade(c, -0.45)}" stroke-width="6"/>'
            + sparkle(188, 78, 13, '#FFFFFF', 0) + SHEEN)


FLAME = ('M 128,246 C 66,246 28,202 32,152 C 36,108 64,84 72,40 C 88,70 96,84 100,98 C 104,64 116,34 128,6 '
         'C 140,34 152,64 156,98 C 160,84 168,70 184,40 C 192,84 220,108 224,152 C 228,202 190,246 128,246 Z')


def sello_fenix(c: str) -> str:  # pluma de fuego: llama de tres lenguas, más clara por dentro (ahí va el número)
    inner = f'<path d="{FLAME}" transform="translate(128 196) scale(0.7) translate(-128 -196)" fill="url(#fire2_b)"/>'
    core = f'<path d="{FLAME}" transform="translate(128 214) scale(0.42) translate(-128 -214)" fill="#FFF4B8" fill-opacity="0.9"/>'
    return blob([f'<path d="{FLAME}"/>'], c, 10) + inner + core + hl('M 70,150 C 72,122 86,104 96,92', 8, 0.5) + SHEEN


def sello_cristal(c: str) -> str:  # estrella de cristal de cinco puntas con facetas rosa y lila (gira sobre su centro)
    R, r = 122, 60
    tips = [(128 + R * math.cos(math.radians(-90 + 72 * k)), 128 + R * math.sin(math.radians(-90 + 72 * k))) for k in range(5)]
    vals = [(128 + r * math.cos(math.radians(-54 + 72 * k)), 128 + r * math.sin(math.radians(-54 + 72 * k))) for k in range(5)]
    out = ''
    for k in range(5):
        t, prev, nxt = tips[k], vals[k - 1], vals[k]
        out += f'<polygon points="{pts((128, 128), prev, t)}" fill="#FFD6EE"/><polygon points="{pts((128, 128), t, nxt)}" fill="#C7A2FF"/>'
    star = pts(*[q for pair in zip(tips, vals) for q in pair])
    out += f'<polygon points="{pts(*[(128 + 0.62 * (x - 128), 128 + 0.62 * (y - 128)) for x, y in vals])}" fill="#FFFFFF" fill-opacity="0.55"/>'
    out += ''.join(f'<path d="M 128,128 L {x:.1f},{y:.1f}" stroke="#FFFFFF" stroke-opacity="0.65" stroke-width="3"/>' for x, y in tips)
    out += f'<polygon points="{star}" fill="none" stroke="{shade(c, -0.42)}" stroke-width="7" stroke-linejoin="round"/>'
    return out + sparkle(tips[1][0] - 16, tips[1][1] + 10, 13, '#FFFFFF', 0)


def sello_medalla(c: str) -> str:  # medalla de oro con su cinta azul: el número va en la cara clara del centro
    rim, blue = shade(c, -0.3), '#3F8CFF'
    straps = ''.join(f'<polygon points="{pts(*q)}" fill="{blue}" stroke="{shade(blue, -0.35)}" stroke-width="8" stroke-linejoin="round"/>'
                     for q in (((54, 4), (104, 4), (146, 86), (104, 102)), ((202, 4), (152, 4), (110, 86), (152, 102))))
    beads = ''.join(f'<circle cx="{128 + 90 * math.cos(math.radians(k * 18)):.1f}" cy="{148 + 90 * math.sin(math.radians(k * 18)):.1f}" r="4.5" '
                    f'fill="{shade(c, 0.55)}"/>' for k in range(20))
    return (straps + hl('M 79,8 L 122,90', 8, 0.6) + hl('M 177,8 L 134,90', 8, 0.6)
            + ink(c) + f'<circle cx="128" cy="148" r="102" fill="url(#ink)" stroke="{rim}" stroke-width="8"/>' + beads
            + f'<circle cx="128" cy="148" r="74" fill="{shade(c, 0.5)}" stroke="{rim}" stroke-width="5"/>' + SHEEN)


def sello_trofeo(c: str) -> str:  # copa de campeón: el número va en la copa, sobre una cara más clara
    cup = '<path d="M 56,34 L 200,34 C 200,128 176,164 128,170 C 80,164 56,128 56,34 Z"/>'
    parts = ['<rect x="42" y="22" width="172" height="26" rx="13"/>', '<rect x="110" y="160" width="36" height="40" rx="8"/>',
             '<rect x="78" y="192" width="100" height="24" rx="9"/>', '<rect x="58" y="210" width="140" height="40" rx="11"/>']
    handles = [('tube', 'M 62,58 C 8,54 10,134 78,140', 18), ('tube', 'M 194,58 C 248,54 246,134 178,140', 18)]
    return (blob(handles + [cup] + parts, c)
            + f'<ellipse cx="128" cy="104" rx="56" ry="52" fill="{shade(c, 0.55)}" fill-opacity="0.7"/>'
            + f'<rect x="100" y="222" width="56" height="16" rx="5" fill="{shade(c, 0.6)}" fill-opacity="0.85"/>' + SHEEN)


def sello_cometa(c: str) -> str:  # cometa: cabeza redonda (ahí va el número) y una cola de luz hacia abajo a la izquierda
    tail = ('<defs><linearGradient id="cola" gradientUnits="userSpaceOnUse" x1="142" y1="116" x2="8" y2="250">'
            f'<stop offset="0" stop-color="{c}"/><stop offset="0.55" stop-color="{shade(c, 0.25)}" stop-opacity="0.75"/>'
            f'<stop offset="1" stop-color="{shade(c, 0.5)}" stop-opacity="0"/></linearGradient>'
            '<filter id="estela" x="-30%" y="-30%" width="160%" height="160%"><feGaussianBlur stdDeviation="2"/></filter></defs>'
            '<path d="M 84,58 C 62,118 34,186 6,250 C 72,224 140,200 200,174 Z" fill="url(#cola)" filter="url(#estela)"/>')
    line = f'fill="none" stroke="{shade(c, -0.2)}" stroke-width="6" stroke-linecap="round"'  # rayas de la cola: se ven en una casilla blanca
    streaks = (f'<path d="M 72,148 C 54,180 36,210 20,236" {line} stroke-opacity="0.55"/>'
               f'<path d="M 124,186 C 94,206 64,224 38,240" {line} stroke-opacity="0.45"/>')
    dots = ''.join(f'<circle cx="{x}" cy="{y}" r="{r}" fill="{shade(c, -0.15)}" fill-opacity="{o}"/>'
                   for x, y, r, o in ((40, 200, 5, 0.7), (82, 218, 4, 0.6), (28, 160, 4, 0.5), (108, 238, 3, 0.5)))
    return (tail + streaks + dots + ink(c) + f'<circle cx="142" cy="116" r="82" fill="url(#ink)" stroke="{shade(c, -0.3)}" stroke-width="8"/>'
            + f'<circle cx="136" cy="122" r="58" fill="{shade(c, 0.6)}" fill-opacity="0.75"/>' + SHEEN)


def bez(p0, p1, p2, p3, t: float):  # punto de una curva de Bézier cúbica y el ángulo de su tangente (grados)
    u = 1 - t
    x = u ** 3 * p0[0] + 3 * u * u * t * p1[0] + 3 * u * t * t * p2[0] + t ** 3 * p3[0]
    y = u ** 3 * p0[1] + 3 * u * u * t * p1[1] + 3 * u * t * t * p2[1] + t ** 3 * p3[1]
    dx = 3 * u * u * (p1[0] - p0[0]) + 6 * u * t * (p2[0] - p1[0]) + 3 * t * t * (p3[0] - p2[0])
    dy = 3 * u * u * (p1[1] - p0[1]) + 6 * u * t * (p2[1] - p1[1]) + 3 * t * t * (p3[1] - p2[1])
    return x, y, math.degrees(math.atan2(dy, dx))


def sello_bola_maestra(c: str) -> str:  # bola de bingo de oro con laurel: el número va en su cara blanca
    leaf, dark = '#4CC47A', '#1C7445'
    laurel = ''
    for side in (-1, 1):
        curve = ((128 + side * 10, 244), (128 + side * 84, 236), (128 + side * 122, 186), (128 + side * 112, 92))
        laurel += f'<path d="M {curve[0][0]},{curve[0][1]} C {curve[1][0]},{curve[1][1]} {curve[2][0]},{curve[2][1]} {curve[3][0]},{curve[3][1]}" fill="none" stroke="{dark}" stroke-width="8" stroke-linecap="round"/>'
        for k in range(6):
            x, y, a = bez(*curve, 0.12 + k * 0.165)
            for out in (-1, 1):  # una hoja a cada lado del tallo
                laurel += (f'<ellipse cx="0" cy="0" rx="19" ry="8.5" transform="translate({x:.1f} {y:.1f}) rotate({a + out * 38:.1f}) translate(14 0)" '
                           f'fill="{leaf}" stroke="{dark}" stroke-width="4"/>')
    ball = (ink(c) + f'<circle cx="128" cy="122" r="90" fill="url(#ink)" stroke="{shade(c, -0.32)}" stroke-width="8"/>'
            + f'<circle cx="128" cy="124" r="56" fill="#FFFDF4" stroke="{shade(c, -0.15)}" stroke-width="6"/>'
            + '<ellipse cx="84" cy="70" rx="26" ry="11" transform="rotate(-38 84 70)" fill="#FFFFFF" fill-opacity="0.55"/>')
    star = f'<polygon points="{star_pts(128, 22, 17, 8)}" fill="{shade(c, 0.35)}" stroke="{shade(c, -0.32)}" stroke-width="4" stroke-linejoin="round"/>'
    return laurel + ball + star


def supernova_nucleo(c: str) -> str:  # el sol de la Supernova: blanco en el centro, oro y naranja en el borde
    return ('<defs><radialGradient id="sol" cx="0.42" cy="0.4" r="0.62"><stop offset="0" stop-color="#FFFFFF"/>'
            '<stop offset="0.35" stop-color="#FFF3B0"/><stop offset="0.75" stop-color="#FFC53D"/><stop offset="1" stop-color="#FF8A2A"/></radialGradient>'
            '<filter id="aura" x="-30%" y="-30%" width="160%" height="160%"><feGaussianBlur stdDeviation="9"/></filter></defs>'
            '<circle cx="128" cy="128" r="112" fill="#FFD45E" fill-opacity="0.45" filter="url(#aura)"/>'
            f'<circle cx="128" cy="128" r="100" fill="url(#sol)" stroke="{shade(c, -0.35)}" stroke-width="6"/>' + SHEEN)


def supernova_rayos(c: str) -> str:  # la corona de rayos que gira detrás del sol (el centro, vacío)
    rays = ''
    for k in range(12):
        a, long = math.radians(k * 30), k % 2 == 0
        ro, half = (124, math.radians(9)) if long else (104, math.radians(6.5))
        ri = 62
        rays += f'<polygon points="{pts((128 + ri * math.cos(a - half), 128 + ri * math.sin(a - half)), (128 + ro * math.cos(a), 128 + ro * math.sin(a)), (128 + ri * math.cos(a + half), 128 + ri * math.sin(a + half)))}"/>'
    return ('<defs><radialGradient id="rayo" gradientUnits="userSpaceOnUse" cx="128" cy="128" r="124"><stop offset="0.5" stop-color="#FFE27A"/>'
            '<stop offset="0.8" stop-color="#FF9A3D"/><stop offset="1" stop-color="#FF6FA8"/></radialGradient>'
            '<filter id="aro" x="-30%" y="-30%" width="160%" height="160%"><feGaussianBlur stdDeviation="6"/></filter></defs>'
            '<circle cx="128" cy="128" r="70" fill="none" stroke="#FFE9A0" stroke-opacity="0.7" stroke-width="16" filter="url(#aro)"/>'
            + rays.replace('/>', f' fill="url(#rayo)" stroke="{shade(c, -0.25)}" stroke-width="3" stroke-linejoin="round"/>'))


def destello() -> str:  # brillo blanco de cuatro puntas con halo (se tiñe en el juego: titilan en sellos, cartones y mascotas)
    return ('<defs><filter id="halo" x="-50%" y="-50%" width="200%" height="200%"><feGaussianBlur stdDeviation="14"/></filter></defs>'
            '<circle cx="128" cy="128" r="54" fill="#FFFFFF" fill-opacity="0.55" filter="url(#halo)"/>'
            + sparkle(128, 128, 120, '#FFFFFF', 0) + '<circle cx="128" cy="128" r="16" fill="#FFFFFF"/>')


def flor_cerezo(cx: float, cy: float, r: float, rot: float) -> str:
    petal = (f'M 0,0 C {-r * 0.62},{-r * 0.3} {-r * 0.56},{-r * 0.96} {-r * 0.18},{-r} L 0,{-r * 0.84} L {r * 0.18},{-r} '
             f'C {r * 0.56},{-r * 0.96} {r * 0.62},{-r * 0.3} 0,0 Z')
    petals = [f'<path d="{petal}" transform="translate({cx} {cy}) rotate({rot + k * 72})"/>' for k in range(5)]
    stamens = ''.join(f'<circle cx="{cx + r * 0.36 * math.cos(math.radians(rot + k * 72 + 36)):.1f}" cy="{cy + r * 0.36 * math.sin(math.radians(rot + k * 72 + 36)):.1f}" r="{r * 0.07:.1f}" fill="#E0457E"/>'
                      for k in range(5))
    return (union(petals, 'url(#sakura)', 7) + f'<circle cx="{cx}" cy="{cy}" r="{r * 0.2:.1f}" fill="url(#yellow_b)" {s(4)}/>' + stamens
            + hl(f'M {cx - r * 0.5:.1f},{cy - r * 0.62:.1f} q {r * 0.18:.1f},{-r * 0.2:.1f} {r * 0.4:.1f},{-r * 0.2:.1f}', 6, 0.7))


def cerezo():  # rama con tres flores de cerezo (la esquina del cartón Jardín de Cerezos)
    branch = tube('M 22,226 C 70,196 116,160 230,48', 18, 'url(#brown)') + tube('M 118,158 C 142,178 166,196 214,204', 12, 'url(#brown)')
    return (branch + flor_cerezo(176, 86, 56, 8) + flor_cerezo(88, 152, 50, -14) + flor_cerezo(206, 196, 36, 20)
            + f'<ellipse cx="44" cy="198" rx="14" ry="18" transform="rotate(-40 44 198)" fill="url(#sakura)" {s(6)}/>')


def noria():  # noria de feria con cabinas de colores (la esquina del cartón Feria)
    cx, cy, R = 128, 108, 88
    legs = tube(f'M {cx},{cy} L 64,236', 15, 'url(#steel)') + tube(f'M {cx},{cy} L 192,236', 15, 'url(#steel)') + tube('M 44,238 L 212,238', 13, 'url(#steel)')
    spokes = ''.join(f'<path d="M {cx},{cy} L {cx + R * math.cos(math.radians(k * 45)):.1f},{cy + R * math.sin(math.radians(k * 45)):.1f}" '
                     'stroke="#E4EBFA" stroke-width="6" stroke-linecap="round"/>' for k in range(8))
    wheel = (f'<circle cx="{cx}" cy="{cy}" r="{R}" fill="none" stroke="{OUT}" stroke-width="24"/>'
             f'<circle cx="{cx}" cy="{cy}" r="{R}" fill="none" stroke="url(#pink)" stroke-width="10"/>'
             f'<circle cx="{cx}" cy="{cy}" r="{R * 0.56:.1f}" fill="none" stroke="#E4EBFA" stroke-width="5"/>')
    cabins = ''.join(f'<rect x="{cx + R * math.cos(math.radians(k * 45 + 22.5)) - 16:.1f}" y="{cy + R * math.sin(math.radians(k * 45 + 22.5)) - 6:.1f}" '
                     f'width="32" height="26" rx="9" fill="url(#{("red", "blue", "gold", "green")[k % 4]}_b)" {s(6)}/>' for k in range(8))
    return (legs + spokes + wheel + cabins + f'<circle cx="{cx}" cy="{cy}" r="17" fill="url(#gold_b)" {s(6)}/>'
            + hl(f'M {cx - 74},{cy - 40} A 84,84 0 0 1 {cx - 34},{cy - 77}', 7, 0.6))


def serpentinas():  # cono de fiesta que suelta serpentinas y confeti (la esquina del cartón Fiesta)
    cone = (f'<polygon points="{pts((28, 234), (72, 104), (154, 186))}" fill="url(#purple)" {s()}/>'
            + f'<path d="M 46,180 L 104,236 M 58,142 L 126,212" stroke="url(#gold)" stroke-width="9"/>'
            + f'<ellipse cx="113" cy="145" rx="58" ry="16" transform="rotate(45 113 145)" fill="url(#pink)" {s(7)}/>')
    ribbons = (tube('M 116,140 C 120,90 178,116 170,70 C 164,38 200,24 228,34', 11, 'url(#cyan)')
               + tube('M 124,150 C 166,140 196,188 232,158', 11, 'url(#lime)')
               + tube('M 108,132 C 92,96 122,58 102,24', 11, 'url(#gold)'))
    confetti = ''.join(f'<rect x="{x - 7}" y="{y - 4}" width="14" height="8" rx="2" transform="rotate({a} {x} {y})" fill="url(#{col}_b)" {s(3)}/>'
                       for x, y, a, col in ((150, 34, 30, 'pink'), (212, 96, -20, 'blue'), (62, 50, 50, 'lime'), (196, 208, 15, 'gold'), (236, 60, 70, 'pink')))
    dots = ''.join(f'<circle cx="{x}" cy="{y}" r="7" fill="url(#{col}_b)" {s(3)}/>' for x, y, col in ((178, 150, 'gold'), (134, 52, 'blue'), (226, 124, 'pink')))
    return cone + ribbons + confetti + dots + hl('M 60,176 L 82,118', 7, 0.5)


def planeta():  # planeta con anillo y estrellas (la esquina del cartón Cosmos)
    ring = 'translate(128 136) rotate(-18)'
    back = (f'<ellipse cx="0" cy="0" rx="118" ry="32" transform="{ring}" fill="none" stroke="{OUT}" stroke-width="22"/>'
            f'<ellipse cx="0" cy="0" rx="118" ry="32" transform="{ring}" fill="none" stroke="url(#orange)" stroke-width="10"/>')
    globe = ('<defs><clipPath id="globo"><circle cx="128" cy="128" r="70"/></clipPath></defs>'
             f'<circle cx="128" cy="128" r="70" fill="url(#purple)" {s()}/>'
             '<g clip-path="url(#globo)"><path d="M 50,104 C 100,92 156,118 210,100" fill="none" stroke="#FFFFFF" stroke-opacity="0.35" stroke-width="12"/>'
             '<path d="M 50,150 C 100,140 156,166 210,150" fill="none" stroke="#3A1E8C" stroke-opacity="0.35" stroke-width="14"/></g>'
             + hl('M 82,96 A 54,54 0 0 1 116,66', 9, 0.6))
    front = (f'<path d="M -118,0 A 118,32 0 0 0 118,0" transform="{ring}" fill="none" stroke="{OUT}" stroke-width="22" stroke-linecap="round"/>'
             f'<path d="M -118,0 A 118,32 0 0 0 118,0" transform="{ring}" fill="none" stroke="url(#orange)" stroke-width="10" stroke-linecap="round"/>')
    return back + globe + front + sparkle(40, 44, 16, '#FFF1B0') + sparkle(222, 214, 12, '#FFF1B0') + sparkle(214, 44, 9, '#FFFFFF')


ESQUINAS = [('noria', noria), ('serpentinas', serpentinas), ('planeta', planeta)]  # dibujos de la esquina de los cartones de nivel


def producto_supernova() -> str:  # icono del producto Marcador Supernova: el sello sobre una casilla
    return (fondo() + f'<rect x="44" y="44" width="168" height="168" rx="30" fill="url(#white)" {s(7)}/>'
            + f'<g transform="translate(128 128) scale(0.6) translate(-128 -128)">{supernova_rayos("#FFC53D")}</g>'
            + f'<g transform="translate(128 128) scale(0.36) translate(-128 -128)">{supernova_nucleo("#FFC53D")}</g>'
            + sparkle(210, 50, 18, '#FFE9A0', 0) + sparkle(50, 210, 11, '#FFE9A0', 0))


def producto_corona_real() -> str:  # icono del producto Cartón Corona Real: el cartón granate y oro con su corona
    cells = ''.join(f'<rect x="{62 + 46 * (k % 3)}" y="{88 + 40 * (k // 3)}" width="38" height="32" rx="7" fill="#FFF4E0" stroke="#3A0716" stroke-opacity="0.35" stroke-width="2"/>'
                    for k in range(9))
    marks = ''.join(f'<circle cx="{81 + 46 * (k % 3)}" cy="{104 + 40 * (k // 3)}" r="12" fill="url(#gold_b)"/>' for k in (0, 4, 8))
    return (fondo() + '<defs><linearGradient id="granate" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#9A2A50"/>'
            '<stop offset="1" stop-color="#4A0A1E"/></linearGradient></defs>'
            + f'<rect x="44" y="62" width="168" height="160" rx="22" fill="url(#granate)" {s(8)}/>'
            + '<rect x="50" y="68" width="156" height="148" rx="17" fill="none" stroke="url(#gold)" stroke-width="5"/>'
            + cells + marks
            + f'<g transform="translate(176 64) rotate(12) scale(0.42) translate(-128 -128)">{corona()}</g>'
            + sparkle(40, 48, 12, '#FFE9A0', 0) + sparkle(224, 214, 10, '#FFE9A0', 0) + sparkle(70, 232, 8, '#FFE9A0', 0))


def producto_mascota(nombre: str) -> str:  # icono del producto de una mascota legendaria: su foto 3D como pegatina
    from PIL import Image
    path = os.path.join(RENDERS, f'mascota-{nombre}.png')
    w, h = Image.open(path).size
    with open(path, 'rb') as f:
        data = base64.b64encode(f.read()).decode()
    k = 220 / max(w, h)  # acabado() la encaja luego en su caja
    foto = f'<image x="{128 - w * k / 2:.1f}" y="{128 - h * k / 2:.1f}" width="{w * k:.1f}" height="{h * k:.1f}" href="data:image/png;base64,{data}"/>'
    return (fondo() + acabado(foto)
            + sparkle(36, 40, 13, '#FFE9A0', 0) + sparkle(222, 218, 10, '#FFE9A0', 0) + sparkle(214, 36, 8, '#FFE9A0', 0))


SELLOS = [  # (archivo, dibujo, color del marcador en Catalog)
    ('clasico', sello_punto, '#FF2E88'), ('lima', sello_punto, '#B6FF3B'), ('cielo', sello_punto, '#2FB8FF'),
    ('sol', sello_punto, '#FF8A3D'), ('estrella', sello_estrella, '#FFC53D'), ('corazon', sello_corazon, '#FF4F7B'),
    ('diamante', sello_diamante, '#5FE3FF'), ('galaxia', sello_galaxia, '#9B6BFF'), ('corona', sello_corona, '#FFC53D'),
    ('menta', sello_punto, '#3DDCB0'), ('lavanda', sello_punto, '#B18CFF'), ('cereza', sello_punto, '#E8384F'),
    ('flor', sello_flor, '#FF7EC4'), ('trebol', sello_trebol, '#3CC46A'), ('luna', sello_luna, '#FFD84A'),
    ('rayo', sello_rayo, '#FFC93A'), ('burbuja', sello_burbuja, '#9DE7FF'), ('huella', sello_huella, '#C98B5E'),
    ('arcoiris', sello_arcoiris, '#FFE07A'), ('copo', sello_copo, '#7FD8FF'),
    ('aurora', sello_aurora, '#3D7BD9'), ('fenix', sello_fenix, '#FF8A2A'), ('cristal', sello_cristal, '#FF9AD8'),
    ('supernova', supernova_nucleo, '#FFC53D'), ('supernova-rayos', supernova_rayos, '#FFC53D'),
    ('medalla', sello_medalla, '#FFB020'), ('trofeo', sello_trofeo, '#FFC53D'), ('cometa', sello_cometa, '#7FD8FF'),
    ('bola-maestra', sello_bola_maestra, '#FFC53D'),
]


def fondo() -> str:  # fondo de los iconos de la tienda de Roblox: azul con rayos suaves
    rays = ''.join(f'<polygon points="{pts((128, 128), (128 + 200 * math.cos(math.radians(a - 5)), 128 + 200 * math.sin(math.radians(a - 5))), (128 + 200 * math.cos(math.radians(a + 5)), 128 + 200 * math.sin(math.radians(a + 5))))}" fill="#FFFFFF" fill-opacity="0.06"/>'
                   for a in range(0, 360, 30))
    return ('<defs><radialGradient id="bg" cx="0.5" cy="0.4" r="0.75"><stop offset="0" stop-color="#3D52C9"/>'
            '<stop offset="1" stop-color="#121844"/></radialGradient></defs>'
            '<rect width="256" height="256" fill="url(#bg)"/>' + rays)


def pase_vip() -> str:
    text = 'x="128" y="230" text-anchor="middle" font-family="Rubik" font-weight="900" font-size="74" letter-spacing="1"'
    return (fondo()
            + f'<g transform="translate(128 98) scale(0.74) translate(-128 -128)">{corona()}</g>'
            + f'<text {text} fill="{OUT}" stroke="{OUT}" stroke-width="14" stroke-linejoin="round">VIP</text>'
            + f'<text {text} fill="url(#gold)">VIP</text>')


def bola(cx: float, cy: float, r: float, color: str, num: str, turn: float = 0) -> str:
    """Bola de bingo como las del juego: cuerpo de color, cara blanca con el número y un brillo arriba a la izquierda.
    turn (-1 a 1) gira la bola: la cara se va hacia ese lado y se estrecha un poco."""
    face, fs = r * 0.6, r * (0.62 if len(num) > 1 else 0.78)
    fx, squeeze = cx + turn * r * 0.3, 1 - abs(turn) * 0.14
    gx, gy = cx - r * 0.42, cy - r * 0.5
    return (f'<circle cx="{cx}" cy="{cy}" r="{r}" fill="url(#{color}_b)" {s()}/>'
            f'<ellipse cx="{fx:.1f}" cy="{cy}" rx="{face * squeeze:.1f}" ry="{face}" fill="url(#white_b)" {s(5)}/>'
            f'<text x="0" y="{fs * 0.36:.1f}" transform="translate({fx:.1f} {cy}) scale({squeeze:.2f} 1)" text-anchor="middle" '
            f'font-family="Rubik" font-weight="900" font-size="{fs:.1f}" fill="{OUT}">{num}</text>'
            f'<ellipse cx="{gx:.1f}" cy="{gy:.1f}" rx="{r * 0.3:.1f}" ry="{r * 0.13:.1f}" transform="rotate(-38 {gx:.1f} {gy:.1f})" '
            'fill="#FFFFFF" fill-opacity="0.6"/>')


def icono_juego() -> str:  # icono del juego en Roblox: tres bolas, la corona y BINGO
    text = 'x="128" y="238" text-anchor="middle" font-family="Rubik" font-weight="900" font-size="58" letter-spacing="1"'
    return (fondo()
            + bola(58, 128, 44, 'blue', '7', -1) + bola(198, 128, 44, 'lime', '52', 1) + bola(128, 134, 60, 'pink', '22')
            + f'<g transform="translate(128 52) rotate(-10) scale(0.42) translate(-128 -128)">{corona()}</g>'
            + sparkle(30, 56, 11, '#FFE9A0', 0) + sparkle(226, 64, 8, '#FFE9A0', 0)
            + f'<text {text} fill="{OUT}" stroke="{OUT}" stroke-width="14" stroke-linejoin="round">BINGO</text>'
            + f'<text {text} fill="url(#gold)">BINGO</text>')


def producto_galaxia() -> str:  # icono del producto Marcador Galaxia: el sello sobre una casilla
    return (fondo() + f'<rect x="44" y="44" width="168" height="168" rx="30" fill="url(#white)" {s(7)}/>'
            + f'<g transform="translate(128 128) scale(0.58) translate(-128 -128)">{sello_galaxia("#9B6BFF")}</g>'
            + sparkle(210, 50, 18, '#FFE9A0', 0) + sparkle(50, 210, 11, '#FFE9A0', 0))


# ---------------------------------------------------------------- insignias (Roblox las recorta en círculo)

def anillo() -> str:  # borde dorado de las insignias, justo dentro del recorte
    return (f'<circle cx="128" cy="128" r="120" fill="none" stroke="{OUT}" stroke-width="13"/>'
            '<circle cx="128" cy="128" r="120" fill="none" stroke="url(#gold)" stroke-width="7"/>')


def rotulo_texto(text: str, x: float, y: float, size: float, fill: str = 'url(#gold)') -> str:  # texto con contorno
    a = f'x="{x}" y="{y}" text-anchor="middle" font-family="Rubik" font-weight="900" font-size="{size}"'
    return (f'<text {a} fill="{OUT}" stroke="{OUT}" stroke-width="{size * 0.2:.1f}" stroke-linejoin="round">{text}</text>'
            f'<text {a} fill="{fill}">{text}</text>')


def insignia_etapa() -> str:  # Primera etapa: medalla con un 1
    medal = (f'<polygon points="204,18 160,18 116,128 152,140" fill="url(#red)" {s()}/>'
             + f'<polygon points="52,18 96,18 140,128 104,140" fill="url(#blue)" {s()}/>'
             + '<path d="M 74,24 L 120,130" stroke="#FFFFFF" stroke-opacity="0.7" stroke-width="5"/>'
             + f'<circle cx="128" cy="170" r="60" fill="url(#gold)" {s()}/>'
             + f'<circle cx="128" cy="170" r="43" fill="url(#gold2_b)" {s(5)}/>'
             + rotulo_texto('1', 128, 194, 64, '#FFF3B5') + hl('M 84,152 A 46,46 0 0 1 108,124', 8, 0.6))
    return fondo() + f'<g transform="translate(128 124) scale(0.8) translate(-128 -128)">{medal}</g>' + anillo()


def insignia_bingo() -> str:  # ¡Bingo!: el trofeo y BINGO debajo
    return (fondo() + f'<g transform="translate(128 108) scale(0.66) translate(-128 -128)">{trofeo()}</g>'
            + sparkle(56, 76, 12, '#FFE9A0', 0) + sparkle(204, 92, 9, '#FFE9A0', 0)
            + rotulo_texto('BINGO', 128, 214, 46) + anillo())


def insignia_modos() -> str:  # Los 4 modos: una bola de cada uno (la Lotería, con su sol)
    sun = f'<g transform="translate(88 172) scale(0.21) translate(-128 -128)">{sol()}</g>'
    return (fondo() + bola(88, 90, 40, 'blue', '75') + bola(168, 90, 40, 'pink', '90')
            + f'<circle cx="88" cy="172" r="40" fill="url(#orange_b)" {s()}/><circle cx="88" cy="172" r="25" fill="url(#white_b)" {s(5)}/>' + sun
            + bola(168, 172, 40, 'purple', '80') + anillo())


def insignia_oro() -> str:  # Cazador de oro: una bola dorada con su estrella y destellos
    return (fondo() + f'<circle cx="128" cy="132" r="76" fill="url(#gold_b)" {s()}/>'
            + f'<circle cx="128" cy="132" r="46" fill="url(#white_b)" {s(6)}/>'
            + f'<polygon points="{star_pts(128, 135, 34, 15)}" fill="url(#gold2_b)" {s(5)}/>'
            + '<ellipse cx="96" cy="94" rx="22" ry="10" transform="rotate(-38 96 94)" fill="#FFFFFF" fill-opacity="0.6"/>'
            + sparkle(52, 62, 16, '#FFE9A0', 0) + sparkle(206, 76, 12, '#FFE9A0', 0) + sparkle(204, 196, 9, '#FFE9A0', 0)
            + anillo())


def insignia_nivel() -> str:  # Nivel 10: estrella dorada con el 10 y NIVEL debajo
    return (fondo() + f'<polygon points="{star_pts(128, 116, 92, 44)}" fill="url(#gold)" {s()}/>'
            + f'<polygon points="{star_pts(128, 116, 50, 24)}" fill="#FFFFFF" fill-opacity="0.25"/>'
            + rotulo_texto('10', 128, 136, 54, '#FFFFFF') + hl('M 98,84 L 112,62', 9, 0.6)
            + rotulo_texto('NIVEL', 128, 222, 36) + anillo())


INSIGNIAS = [('etapa', insignia_etapa), ('bingo', insignia_bingo), ('modos', insignia_modos), ('oro', insignia_oro), ('nivel', insignia_nivel)]


def rasterize(body: str, out: str, size: int = 256):
    svg = f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 256 256" width="256" height="256">{defs()}{body}</svg>'
    with tempfile.NamedTemporaryFile('w', suffix='.svg', delete=False) as f:
        f.write(svg)
    try:
        subprocess.run(['resvg', '-w', str(size), '-h', str(size), f.name, out], check=True)
    finally:
        os.unlink(f.name)


def render(name: str, body: str, size: int = 256) -> str:
    out = os.path.join(DEST, name + '.png')
    rasterize(body, out, size)
    return out


# ---------------------------------------------------------------- acabado de pegatina (Lotería, corona y reacciones)
# Borde blanco y sombra suave debajo (se leen sobre cualquier fondo), luz de arriba a la izquierda y sombra abajo a la
# derecha (volumen), y todos encajados en la misma caja: los pequeños crecen y los que tocaban el borde ya no se cortan.

SAFE = (10, 8, 246, 238)  # caja del dibujo, con sitio para el borde blanco y la sombra
GROW = 1.12  # lo más que crece un dibujo pequeño
FINISH = (
    '<filter id="pegatina" x="-15%" y="-15%" width="130%" height="135%">'
    '<feMorphology in="SourceAlpha" operator="dilate" radius="6" result="d"/>'
    '<feFlood flood-color="#FFFFFF"/><feComposite in2="d" operator="in" result="w"/>'
    '<feGaussianBlur in="d" stdDeviation="4"/><feOffset dy="6" result="sb"/>'
    f'<feFlood flood-color="{OUT}" flood-opacity="0.3"/><feComposite in2="sb" operator="in" result="sh"/>'
    '<feMerge><feMergeNode in="sh"/><feMergeNode in="w"/></feMerge></filter>'
    '<filter id="silueta"><feFlood flood-color="#FFFFFF"/><feComposite in2="SourceAlpha" operator="in"/></filter>'
    '<linearGradient id="luz" gradientUnits="userSpaceOnUse" x1="40" y1="30" x2="216" y2="236"><stop offset="0" stop-color="#FFFFFF"/>'
    '<stop offset="0.5" stop-color="#808080"/><stop offset="1" stop-color="#000000"/></linearGradient>'
)


def acabado(body: str) -> str:
    from PIL import Image
    with tempfile.TemporaryDirectory() as tmp:
        probe = os.path.join(tmp, 'medida.png')
        rasterize(body, probe)
        x0, y0, x1, y1 = Image.open(probe).getchannel('A').point(lambda a: 255 if a > 40 else 0).getbbox()
    k = min((SAFE[2] - SAFE[0]) / (x1 - x0), (SAFE[3] - SAFE[1]) / (y1 - y0), GROW)
    fit = f'translate({(SAFE[0] + SAFE[2]) / 2} {(SAFE[1] + SAFE[3]) / 2}) scale({k:.4f}) translate({-(x0 + x1) / 2} {-(y0 + y1) / 2})'
    return (f'<defs>{FINISH}<g id="dib" transform="{fit}">{body}</g>'
            '<mask id="sil" maskUnits="userSpaceOnUse" x="0" y="0" width="256" height="256"><use href="#dib" filter="url(#silueta)"/></mask></defs>'
            '<use href="#dib" filter="url(#pegatina)"/>'
            '<g style="isolation:isolate"><use href="#dib"/>'
            '<rect width="256" height="256" fill="url(#luz)" mask="url(#sil)" opacity="0.6" style="mix-blend-mode:soft-light"/></g>')


def main():
    os.makedirs(DEST, exist_ok=True)
    made = []
    for i, (name, draw) in enumerate(LOTERIA, 1):
        made.append(render(f'loteria-{i:02d}-{name}', acabado(draw())))
    made.append(render('corona', acabado(corona())))
    made.append(render('aplauso', acabado(aplauso())))
    for name, draw, color in SELLOS:
        made.append(render(f'sello-{name}', draw(color)))
    made.append(render('destello', destello()))
    made.append(render('cerezo', acabado(cerezo())))
    for name, draw in ESQUINAS:
        made.append(render(f'esquina-{name}', acabado(draw())))
    made.append(render('pase-vip', pase_vip(), 512))
    made.append(render('producto-supernova', producto_supernova(), 512))
    made.append(render('producto-corona-real', producto_corona_real(), 512))
    made.append(render('producto-galaxia', producto_galaxia(), 512))
    made.append(render('icono-juego', icono_juego(), 512))
    made.append(render('producto-ballena', producto_mascota('ballena'), 512))
    made.append(render('producto-leon', producto_mascota('leon'), 512))
    for name, draw in INSIGNIAS:
        made.append(render(f'insignia-{name}', draw(), 512))
    assert len(made) == 36 + 2 + len(SELLOS) + 2 + len(ESQUINAS) + 7 + len(INSIGNIAS), len(made)
    print(f'{len(made)} dibujos en {DEST}')
    if len(sys.argv) > 1:  # hoja de muestra: grande sobre el color de una casilla y pequeña como en un móvil
        from PIL import Image
        cols, big, small = 9, 128, 48
        rows = math.ceil(len(made) / cols)
        sheet = Image.new('RGBA', (cols * (big + small + 24), rows * (big + 16)), '#1A2560')
        for k, path in enumerate(made):
            im = Image.open(path).convert('RGBA')
            x, y = (k % cols) * (big + small + 24), (k // cols) * (big + 16)
            cell = Image.new('RGBA', (big + small + 16, big + 8), '#EEF3FF')
            cell.alpha_composite(im.resize((big, big), Image.LANCZOS), (4, 4))
            cell.alpha_composite(im.resize((small, small), Image.LANCZOS), (big + 10, 4))
            sheet.alpha_composite(cell, (x + 4, y + 4))
        sheet.save(sys.argv[1])
        print('hoja:', sys.argv[1])


if __name__ == '__main__':
    main()
