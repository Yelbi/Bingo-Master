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


FLAME = ('M 128,246 C 66,246 28,202 32,152 C 36,108 64,84 72,40 C 88,70 96,84 100,98 C 104,64 116,34 128,6 '
         'C 140,34 152,64 156,98 C 160,84 168,70 184,40 C 192,84 220,108 224,152 C 228,202 190,246 128,246 Z')


def bez(p0, p1, p2, p3, t: float):  # punto de una curva de Bézier cúbica y el ángulo de su tangente (grados)
    u = 1 - t
    x = u ** 3 * p0[0] + 3 * u * u * t * p1[0] + 3 * u * t * t * p2[0] + t ** 3 * p3[0]
    y = u ** 3 * p0[1] + 3 * u * u * t * p1[1] + 3 * u * t * t * p2[1] + t ** 3 * p3[1]
    dx = 3 * u * u * (p1[0] - p0[0]) + 6 * u * t * (p2[0] - p1[0]) + 3 * t * t * (p3[0] - p2[0])
    dy = 3 * u * u * (p1[1] - p0[1]) + 6 * u * t * (p2[1] - p1[1]) + 3 * t * t * (p3[1] - p2[1])
    return x, y, math.degrees(math.atan2(dy, dx))


# Sellos de raro a legendario: formas de gominola (relief: sombra, borde hondo, bisel y brillo) con una placa
# hundida (plate) donde cae el número. Las sombras giran de tono (deep) en vez de ensuciarse de gris.

# ---------------------------------------------------------------- color

IDS = iter(range(10 ** 6))  # sufijo de los id de cada relief y plate: únicos aunque un SVG junte varios sellos
BOX = 'maskUnits="userSpaceOnUse" x="-10" y="-10" width="276" height="276"'
FULL = '<rect x="-10" y="-10" width="276" height="276"'


def rgb(c):
    return tuple(int(c[i:i + 2], 16) / 255 for i in (1, 3, 5))


def hexc(t) -> str:
    return '#' + ''.join(f'{max(0, min(255, round(v * 255))):02X}' for v in t)


def mix(a: str, b: str, t: float) -> str:
    return hexc(tuple(x + (y - x) * t for x, y in zip(rgb(a), rgb(b))))


SH = (0.86, 0.46, 0.64)  # las sombras giran hacia el rojo violáceo: un oscuro de color, no gris ni verdoso


def deep(c: str, k: float) -> str:
    return hexc(tuple(a + (a * s - a) * k for a, s in zip(rgb(c), SH)))


def bright(c: str, k: float) -> str:
    return mix(c, '#FFFDF2', k)


def rimc(c: str) -> str:  # borde: la sombra más honda
    return hexc(tuple(v * 0.8 for v in rgb(deep(c, 1))))


# ---------------------------------------------------------------- formas

def paint(shapes, fill, stroke=None, w=0, transform='', extra='') -> str:
    """Formas (etiquetas sin relleno ni trazo, o ('tube', d, ancho)) pintadas de `fill`; con `stroke`, con un borde de `w`."""
    out = []
    for sh in shapes:
        if isinstance(sh, tuple):
            _, d, width = sh
            out.append(f'<path d="{d}" fill="none" stroke="{stroke or fill}" stroke-width="{width + (w if stroke else 0)}" '
                       f'stroke-linecap="round" stroke-linejoin="round"{extra}/>')
        else:
            line = f' stroke="{stroke}" stroke-width="{w}" stroke-linejoin="round"' if stroke else ''
            out.append(sh.replace('/>', f' fill="{fill}"{line}{extra}/>'))
    g = ''.join(out)
    return f'<g transform="{transform}">{g}</g>' if transform else g


def corners(ps, r) -> str:  # polígono cerrado con las esquinas redondeadas (hasta r px)
    def toward(a, b, dist):
        L = math.hypot(b[0] - a[0], b[1] - a[1])
        k = min(dist, L / 2) / L
        return a[0] + (b[0] - a[0]) * k, a[1] + (b[1] - a[1]) * k
    d = []
    for i, p1 in enumerate(ps):
        a, b = toward(p1, ps[i - 1], r), toward(p1, ps[(i + 1) % len(ps)], r)
        d.append(f'{"L" if d else "M"} {a[0]:.1f},{a[1]:.1f} Q {p1[0]:.1f},{p1[1]:.1f} {b[0]:.1f},{b[1]:.1f}')
    return ' '.join(d) + ' Z'


def star_list(cx, cy, R, r, n=5, rot=-90):
    return [(cx + (R if i % 2 == 0 else r) * math.cos(math.radians(rot + i * 180 / n)),
             cy + (R if i % 2 == 0 else r) * math.sin(math.radians(rot + i * 180 / n))) for i in range(2 * n)]


def scaled(shape: str, k: float, cx: float, cy: float) -> str:  # la misma forma, escalada alrededor de (cx, cy)
    return f'<g transform="translate({cx} {cy}) scale({k}) translate({-cx} {-cy})">{shape}</g>'


def crescent(x1, y1, r1, x2, y2, r2) -> str:  # el círculo 1 sin el círculo 2 (luna): camino cerrado
    dx, dy = x2 - x1, y2 - y1
    d = math.hypot(dx, dy)
    a = (r1 * r1 - r2 * r2 + d * d) / (2 * d)
    h = math.sqrt(r1 * r1 - a * a)
    xm, ym = x1 + a * dx / d, y1 + a * dy / d
    p, q = (xm + h * dy / d, ym - h * dx / d), (xm - h * dy / d, ym + h * dx / d)
    top, bot = (p, q) if p[1] < q[1] else (q, p)
    return (f'M {top[0]:.1f},{top[1]:.1f} A {r1},{r1} 0 1 0 {bot[0]:.1f},{bot[1]:.1f} '
            f'A {r2},{r2} 0 0 1 {top[0]:.1f},{top[1]:.1f} Z')


# ---------------------------------------------------------------- acabado

def relief(p, shapes, c, w=12, shadow=True, spin=False, light=0.6, dark=0.3, gloss=(), bev=(6, 8), fill=None, rim=None,
           top=None, bottom=None, inside='') -> str:
    """Forma de gominola: sombra suave debajo, borde de color hondo, relleno con luz arriba a la izquierda, bisel por dentro
    (luz arriba a la izquierda, sombra abajo a la derecha) y brillos. p: prefijo de los id, único en el dibujo.
    spin: el dibujo gira en el juego, así que su sombra va centrada. gloss: elementos de brillo (fill="url(#{p}gl)")."""
    p = f'{p}{next(IDS)}'
    rim = rim or rimc(c)
    fill = fill or f'url(#{p}ink)'
    bx, by = bev
    out = [f'<defs><radialGradient id="{p}ink" gradientUnits="userSpaceOnUse" cx="96" cy="70" r="210">'
           f'<stop offset="0" stop-color="{top or bright(c, 0.5)}"/><stop offset="0.48" stop-color="{c}"/>'
           f'<stop offset="1" stop-color="{bottom or deep(c, 0.5)}"/></radialGradient>'
           f'<filter id="{p}bl" x="-20%" y="-20%" width="140%" height="140%"><feGaussianBlur stdDeviation="{max(bx, by) * 0.55:.1f}"/></filter>'
           f'<filter id="{p}sh" x="-20%" y="-20%" width="140%" height="150%"><feGaussianBlur stdDeviation="4.5"/>'
           f'<feOffset dy="{0 if spin else 6}"/></filter>'
           f'<mask id="{p}m" {BOX}>{paint(shapes, "#FFFFFF")}</mask>'
           f'<mask id="{p}hi" {BOX}><g filter="url(#{p}bl)">{paint(shapes, "#FFFFFF")}{paint(shapes, "#000000", transform=f"translate({bx} {by})")}</g></mask>'
           f'<mask id="{p}lo" {BOX}><g filter="url(#{p}bl)">{paint(shapes, "#FFFFFF")}{paint(shapes, "#000000", transform=f"translate({-bx} {-by})")}</g></mask>'
           f'<linearGradient id="{p}gl" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#FFFFFF" stop-opacity="0.9"/>'
           '<stop offset="1" stop-color="#FFFFFF" stop-opacity="0.05"/></linearGradient></defs>']
    if shadow:
        out.append(f'<g filter="url(#{p}sh)" opacity="0.3">{paint(shapes, OUT, stroke=OUT, w=w)}</g>')
    out.append(paint(shapes, rim, stroke=rim, w=w) + paint(shapes, fill))
    inner = (inside + f'{FULL} fill="#FFFFFF" fill-opacity="{light}" mask="url(#{p}hi)"/>'
             f'{FULL} fill="{deep(c, 0.9)}" fill-opacity="{dark}" mask="url(#{p}lo)"/>' + ''.join(gloss).replace('{p}', p))
    out.append(f'<g mask="url(#{p}m)">{inner}</g>')
    return ''.join(out)


def shine(cx, cy, rx, ry, rot) -> str:  # brillo de caramelo (dentro de relief)
    return f'<ellipse cx="{cx}" cy="{cy}" rx="{rx}" ry="{ry}" transform="rotate({rot} {cx} {cy})" fill="url(#{{p}}gl)"/>'


def dot(x, y, r, o=0.9) -> str:  # punto de luz
    return f'<circle cx="{x}" cy="{y}" r="{r}" fill="#FFFFFF" fill-opacity="{o}"/>'


def plate(p, shape, hi, lo, edge, sink=0.42) -> str:
    """Placa hundida para el número: lisa y más clara (hi arriba, lo abajo), con sombra por dentro arriba y un filo de luz debajo."""
    p = f'{p}{next(IDS)}'
    return (f'<defs><linearGradient id="{p}pf" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="{hi}"/>'
            f'<stop offset="1" stop-color="{lo}"/></linearGradient>'
            f'<filter id="{p}pb" x="-20%" y="-20%" width="140%" height="140%"><feGaussianBlur stdDeviation="2.5"/></filter>'
            f'<mask id="{p}pm" {BOX}>{paint([shape], "#FFFFFF")}</mask>'
            f'<mask id="{p}ps" {BOX}><g filter="url(#{p}pb)">{paint([shape], "#FFFFFF")}{paint([shape], "#000000", transform="translate(0 7)")}</g></mask></defs>'
            + paint([shape], '#FFFFFF', transform='translate(0 2.5)', extra=' fill-opacity="0.75"')
            + paint([shape], f'url(#{p}pf)', stroke=edge, w=3)
            + f'<g mask="url(#{p}pm)">{FULL} fill="{edge}" fill-opacity="{sink}" mask="url(#{p}ps)"/></g>')


# ---------------------------------------------------------------- raros

def sello_estrella(c):
    big = f'<path d="{corners(star_list(128, 136, 114, 60), 16)}"/>'
    small = f'<path d="{corners(star_list(128, 136, 66, 35), 8)}"/>'
    return (relief('a', [big], c, gloss=[shine(92, 88, 28, 15, -36), dot(68, 104, 5)])
            + plate('b', small, bright(c, 0.55), bright(c, 0.3), deep(c, 0.55)))


HEART2 = 'M128,228 C 50,176 14,130 26,84 C 38,40 100,30 128,76 C 156,30 218,40 230,84 C 242,130 206,176 128,228 Z'


def sello_corazon(c):
    heart = f'<path d="{HEART2}"/>'
    return (relief('a', [heart], c, gloss=[shine(76, 82, 30, 17, -40), dot(52, 108, 5)])
            + plate('b', scaled(heart, 0.68, 128, 140), deep(c, 0.8), deep(c, 1), rimc(c), 0.3))


def sello_flor(c):
    petals = []
    for k in range(5):
        a = -90 + k * 72
        x, y = 128 + 62 * math.cos(math.radians(a)), 132 + 62 * math.sin(math.radians(a))
        petals.append(f'<ellipse cx="{x:.1f}" cy="{y:.1f}" rx="46" ry="60" transform="rotate({a + 90} {x:.1f} {y:.1f})"/>')
    creases = ''.join(f'<path d="M {128 + 56 * math.cos(math.radians(a)):.1f},{132 + 56 * math.sin(math.radians(a)):.1f} '
                      f'L {128 + 92 * math.cos(math.radians(a)):.1f},{132 + 92 * math.sin(math.radians(a)):.1f}" stroke="{deep(c, 0.6)}" '
                      'stroke-opacity="0.55" stroke-width="4" stroke-linecap="round"/>' for a in (-54 + 72 * k for k in range(5)))
    veins = ''.join(f'<path d="M {128 + 70 * math.cos(math.radians(a)):.1f},{132 + 70 * math.sin(math.radians(a)):.1f} '
                    f'L {128 + 104 * math.cos(math.radians(a)):.1f},{132 + 104 * math.sin(math.radians(a)):.1f}" stroke="#FFFFFF" '
                    'stroke-opacity="0.45" stroke-width="5" stroke-linecap="round"/>' for a in (-90 + 72 * k for k in range(5)))
    gold = '#FFD45E'
    seeds = ''.join(f'<circle cx="{128 + 47 * math.cos(math.radians(a)):.1f}" cy="{132 + 47 * math.sin(math.radians(a)):.1f}" r="3.2" '
                    f'fill="{deep(gold, 0.55)}" fill-opacity="0.7"/>' for a in range(0, 360, 24))
    center = '<circle cx="128" cy="132" r="58"/>'
    return (relief('a', petals, c, gloss=[shine(84, 64, 24, 12, -50)]) + creases + veins
            + relief('c', [center], gold, 8, shadow=False, light=0.7, gloss=[shine(108, 96, 22, 10, -30)]) + seeds)


def sello_trebol(c):
    leaves = [f'<path d="{HEART2}" transform="translate(128 124) rotate({a}) translate(0 -6) scale(0.5) translate(-128 -228)"/>'
              for a in (45, 135, 225, 315)]
    stem = ('tube', 'M 128,140 C 134,178 152,206 180,230', 16)
    veins = ''.join(f'<path d="M {128 + 26 * math.sin(math.radians(a)):.1f},{124 - 26 * math.cos(math.radians(a)):.1f} '
                    f'L {128 + 74 * math.sin(math.radians(a)):.1f},{124 - 74 * math.cos(math.radians(a)):.1f}" stroke="{bright(c, 0.6)}" '
                    'stroke-opacity="0.6" stroke-width="5" stroke-linecap="round"/>' for a in (45, 135, 225, 315))
    return relief('a', [stem] + leaves, c, gloss=[shine(70, 70, 22, 12, -45), shine(176, 64, 16, 8, -45)]) + veins


def sello_luna(c):
    disk = '<circle cx="128" cy="128" r="108"/>'
    night = '#DCD6FF'
    lit = f'<path d="{crescent(128, 128, 108, 176, 118, 96)}"/>'
    craters = ''.join(f'<circle cx="{x}" cy="{y}" r="{r}" fill="{deep(c, 0.35)}" fill-opacity="0.6"/>'
                      f'<path d="M {x - r * 0.7:.1f},{y + r * 0.7:.1f} A {r},{r} 0 0 0 {x + r * 0.7:.1f},{y + r * 0.7:.1f}" fill="none" '
                      f'stroke="#FFFFFF" stroke-opacity="0.55" stroke-width="2.5" stroke-linecap="round"/>'
                      for x, y, r in ((52, 98, 9), (40, 150, 6), (74, 196, 7)))
    dim = ''.join(f'<circle cx="{x}" cy="{y}" r="{r}" fill="{deep(night, 0.25)}" fill-opacity="0.45"/>'
                  for x, y, r in ((196, 66, 9), (214, 168, 7), (160, 214, 6)))
    return (relief('a', [disk], night, 10, light=0.7, dark=0.25, rim=deep(night, 0.75)) + dim
            + relief('b', [lit], c, 10, shadow=False, gloss=[shine(56, 86, 12, 26, 20)]) + craters
            + sparkle(204, 110, 9, '#FFFFFF', 0))


def sello_rayo(c):
    bolt = f'<path d="{corners([(104, 12), (204, 12), (160, 92), (218, 92), (98, 244), (124, 154), (40, 154)], 10)}"/>'
    return relief('a', [bolt], c, gloss=[shine(130, 36, 30, 9, -32), dot(90, 128, 4.5)])


def sello_huella(c):
    pad = ('<path d="M 128,86 C 174,86 220,128 220,172 C 220,204 194,218 168,208 C 154,202 142,198 128,198 C 114,198 102,202 88,208 '
           'C 62,218 36,204 36,172 C 36,128 82,86 128,86 Z"/>')
    toes = [(50, 86, 22, 28, -28), (96, 42, 24, 30, -10), (160, 42, 24, 30, 10), (206, 86, 22, 28, 28)]
    toe = [f'<ellipse cx="{x}" cy="{y}" rx="{rx}" ry="{ry}" transform="rotate({r} {x} {y})"/>' for x, y, rx, ry, r in toes]
    bean = '#FFB4C4'
    beans = ''.join(plate(f't{k}', f'<ellipse cx="{x}" cy="{y + 2}" rx="{rx * 0.6:.1f}" ry="{ry * 0.62:.1f}" transform="rotate({r} {x} {y + 2})"/>',
                          bright(bean, 0.35), bean, deep(bean, 0.5), 0.3) for k, (x, y, rx, ry, r) in enumerate(toes))
    inner = scaled(pad, 0.74, 128, 156)
    return (relief('a', [pad] + toe, c, gloss=[shine(98, 104, 26, 11, -30)])
            + beans + plate('p', inner, bright(bean, 0.35), bean, deep(bean, 0.5), 0.3))


def sello_medalla(c):
    blue = '#3F8CFF'
    straps = [((222, 10), (166, 10), (108, 92), (150, 106)), ((34, 10), (90, 10), (148, 92), (106, 106))]
    out = ''
    for k, q in enumerate(straps):
        band = f'<polygon points="{pts(*q)}"/>'
        out += relief(f's{k}', [band], blue, 8, light=0.45)
        mid = [((q[0][0] + q[1][0]) / 2, q[0][1]), ((q[2][0] + q[3][0]) / 2, (q[2][1] + q[3][1]) / 2)]
        out += f'<path d="M {mid[0][0]:.1f},{mid[0][1] + 4} L {mid[1][0]:.1f},{mid[1][1] - 6}" stroke="#FFFFFF" stroke-opacity="0.8" stroke-width="9"/>'
    wavy = pts(*[(128 + (90 + 4.5 * math.cos(20 * t)) * math.cos(t), 144 + (90 + 4.5 * math.cos(20 * t)) * math.sin(t))
                 for t in (2 * math.pi * i / 200 for i in range(200))])
    medal = f'<polygon points="{wavy}"/>'
    ring = f'<circle cx="128" cy="144" r="72" fill="none" stroke="{deep(c, 0.6)}" stroke-opacity="0.6" stroke-width="3"/>'
    return (out + relief('m', [medal], c, gloss=[shine(84, 96, 26, 12, -40), dot(62, 124, 4.5)]) + ring
            + plate('f', '<circle cx="128" cy="144" r="64"/>', bright(c, 0.55), bright(c, 0.3), deep(c, 0.55)))


# ---------------------------------------------------------------- épicos

def sello_burbuja(c):
    ball = '<circle cx="128" cy="128" r="106"/>'
    iris = ('<defs><linearGradient id="iris" x1="0.1" y1="0" x2="0.9" y2="1"><stop offset="0" stop-color="#FF9AD5"/>'
            '<stop offset="0.28" stop-color="#FFE58A"/><stop offset="0.5" stop-color="#A6F5B0"/><stop offset="0.72" stop-color="#7FD8FF"/>'
            '<stop offset="1" stop-color="#B79BFF"/></linearGradient>'
            '<radialGradient id="film" cx="0.5" cy="0.5" r="0.5"><stop offset="0.55" stop-color="#FFFFFF" stop-opacity="0"/>'
            '<stop offset="1" stop-color="#FFFFFF" stop-opacity="1"/></radialGradient>'
            '<mask id="ring" maskUnits="userSpaceOnUse" x="0" y="0" width="256" height="256"><circle cx="128" cy="128" r="106" fill="url(#film)"/></mask></defs>')
    inside = (iris + '<circle cx="128" cy="128" r="106" fill="url(#iris)" mask="url(#ring)"/>'
              '<path d="M 46,116 A 84,84 0 0 1 104,46" fill="none" stroke="#FFFFFF" stroke-width="15" stroke-linecap="round"/>'
              '<path d="M 186,206 A 84,84 0 0 0 214,164" fill="none" stroke="#FFFFFF" stroke-opacity="0.7" stroke-width="9" stroke-linecap="round"/>'
              + dot(56, 140, 7) + dot(124, 38, 4, 0.8))
    small = ''.join(relief(f'm{k}', [f'<circle cx="{x}" cy="{y}" r="{r}"/>'], c, 4, shadow=False, light=0.8, top='#FFFFFF', bottom=bright(c, 0.2),
                           gloss=[dot(x - r * 0.35, y - r * 0.35, r * 0.28)]) for k, (x, y, r) in enumerate(((226, 34, 13), (34, 226, 10))))
    return relief('a', [ball], c, 6, light=0.5, dark=0.12, top='#FFFFFF', bottom=bright(c, 0.35), inside=inside) + small


def sello_diamante(c):
    O = [(128, 14), (240, 126), (128, 238), (16, 126)]
    T = [(128, 60), (174, 80), (194, 126), (174, 172), (128, 192), (82, 172), (62, 126), (82, 80)]
    gem = f'<path d="{corners(O, 8)}"/>'
    tones = ['#E2FBFF', '#B9F2FF', '#7FDDF5', '#45BDE6', '#2A9FD0', '#3FB2DE', '#8FE3F7', '#C9F6FF']
    facets = ''
    for k in range(8):  # cada lado del rombo, partido en dos triángulos que llegan a la mesa
        a, b = T[k], T[(k + 1) % 8]
        tip = O[((k + 1) // 2) % 4]
        facets += f'<polygon points="{pts(a, b, tip)}" fill="{tones[k]}"/>'
        if k % 2 == 0:
            facets += f'<polygon points="{pts(a, O[(k // 2) % 4], tip)}" fill="{tones[k - 1]}"/>'
    facets += ''.join(f'<path d="M {T[k][0]},{T[k][1]} L {O[((k + 1) // 2) % 4][0]},{O[((k + 1) // 2) % 4][1]}" stroke="#FFFFFF" '
                      'stroke-opacity="0.55" stroke-width="2.5"/>' for k in range(8))
    table = f'<polygon points="{pts(*T)}"/>'
    return (relief('a', [gem], c, 10, light=0.5, dark=0.25, inside=facets)
            + plate('t', table, '#F4FEFF', '#B8F0FF', '#4BA9D6', 0.25))


def sello_arcoiris(c):
    cx, cy = 128, 152
    arch = f'<path d="M 12,{cy} A 116,116 0 0 1 244,{cy} L 190,{cy} A 62,62 0 0 0 66,{cy} Z"/>'
    bands = ['#FF5D6C', '#FF9F43', '#FFD93D', '#5BD46B', '#4DA3FF', '#9B7BFF']
    step = (116 - 62) / len(bands)
    inside = ''.join(f'<path d="M {cx - r:.1f},{cy + 2} A {r:.1f},{r:.1f} 0 0 1 {cx + r:.1f},{cy + 2}" fill="none" stroke="{col}" stroke-width="{step + 0.6:.1f}"/>'
                     for col, r in zip(bands, (116 - step * (k + 0.5) for k in range(len(bands)))))
    sky = f'<circle cx="{cx}" cy="{cy}" r="62" fill="#EAF8FF"/>'
    cloud = ['<circle cx="54" cy="182" r="38"/>', '<circle cx="98" cy="160" r="44"/>', '<circle cx="150" cy="164" r="44"/>',
             '<circle cx="196" cy="170" r="38"/>', '<ellipse cx="128" cy="204" rx="108" ry="28"/>']
    return (sky + relief('a', [arch], c, 8, light=0.55, dark=0.2, rim='#7C5BC0', inside=inside,
                         gloss=[shine(70, 70, 30, 10, -42)])
            + relief('k', cloud, '#F4F9FF', 8, light=0.9, dark=0.28, rim='#9DB4E6', top='#FFFFFF', bottom='#D5E4FF'))


def sello_copo(c):
    arms = []
    for k in range(6):
        a = math.radians(-90 + k * 60)
        arms.append(('tube', f'M 128,128 L {128 + 104 * math.cos(a):.1f},{128 + 104 * math.sin(a):.1f}', 28))
        px, py = 128 + 74 * math.cos(a), 128 + 74 * math.sin(a)
        for side in (-1, 1):
            b = a + side * math.radians(48)
            arms.append(('tube', f'M {px:.1f},{py:.1f} L {px + 30 * math.cos(b):.1f},{py + 30 * math.sin(b):.1f}', 17))
    core = ''.join(f'<path d="M {128 + 70 * math.cos(math.radians(-90 + k * 60)):.1f},{128 + 70 * math.sin(math.radians(-90 + k * 60)):.1f} '
                   f'L {128 + 100 * math.cos(math.radians(-90 + k * 60)):.1f},{128 + 100 * math.sin(math.radians(-90 + k * 60)):.1f}" '
                   'stroke="#FFFFFF" stroke-opacity="0.75" stroke-width="7" stroke-linecap="round"/>' for k in range(6))
    hexa = f'<polygon points="{pts(*[(128 + 68 * math.cos(math.radians(-90 + k * 60)), 128 + 68 * math.sin(math.radians(-90 + k * 60))) for k in range(6)])}"/>'
    return (relief('a', arms, c, 10, inside=core) + relief('h', [hexa], c, 8, shadow=False, gloss=[shine(104, 84, 26, 10, -30)])
            + plate('p', scaled(hexa, 0.8, 128, 128), '#F6FDFF', '#C8EEFF', deep(c, 0.6), 0.3))


def sello_trofeo(c):
    metal = (f'<defs><linearGradient id="metal" x1="0" y1="0" x2="1" y2="0"><stop offset="0" stop-color="{deep(c, 0.35)}"/>'
             f'<stop offset="0.22" stop-color="{bright(c, 0.65)}"/><stop offset="0.45" stop-color="{c}"/>'
             f'<stop offset="0.8" stop-color="{deep(c, 0.5)}"/><stop offset="1" stop-color="{deep(c, 0.25)}"/></linearGradient></defs>')
    cup = '<path d="M 54,34 L 202,34 C 202,122 178,158 128,164 C 78,158 54,122 54,34 Z"/>'
    parts = ['<rect x="40" y="22" width="176" height="26" rx="13"/>', '<rect x="112" y="156" width="32" height="32" rx="6"/>',
             '<rect x="82" y="182" width="92" height="20" rx="8"/>', '<rect x="60" y="198" width="136" height="36" rx="10"/>']
    handles = [('tube', 'M 60,58 C 8,54 12,128 76,132', 16), ('tube', 'M 196,58 C 248,54 244,128 180,132', 16)]
    plaque = ('<rect x="96" y="207" width="64" height="18" rx="5" fill="#2B3A7A" stroke="#1B2552" stroke-width="2.5"/>'
              f'<polygon points="{star_pts_s(128, 216, 7, 3)}" fill="{bright(c, 0.4)}"/>')
    return (metal + relief('a', handles + [cup] + parts, c, 10, fill='url(#metal)', gloss=[shine(84, 70, 12, 32, 8)])
            + plate('f', '<ellipse cx="128" cy="104" rx="58" ry="46"/>', bright(c, 0.6), bright(c, 0.3), deep(c, 0.55)) + plaque)


def star_pts_s(cx, cy, R, r):
    return pts(*star_list(cx, cy, R, r))


# ---------------------------------------------------------------- míticos

def sello_aurora(c):
    lens = '<circle cx="128" cy="128" r="102"/>'
    sky = ('<defs><linearGradient id="noche" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#2D5FC4"/>'
           '<stop offset="0.55" stop-color="#16276E"/><stop offset="1" stop-color="#0C1442"/></linearGradient>'
           '<linearGradient id="cortina1" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#7DFFC8" stop-opacity="0"/>'
           '<stop offset="0.75" stop-color="#7DFFC8" stop-opacity="0.75"/><stop offset="1" stop-color="#D8FFF0" stop-opacity="0.95"/></linearGradient>'
           '<linearGradient id="cortina2" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#C39BFF" stop-opacity="0"/>'
           '<stop offset="0.75" stop-color="#B48CFF" stop-opacity="0.7"/><stop offset="1" stop-color="#F0D8FF" stop-opacity="0.9"/></linearGradient>'
           '<filter id="velo" x="-20%" y="-20%" width="140%" height="140%"><feGaussianBlur stdDeviation="2.5"/></filter></defs>')
    def band(y0, amp, h, grad):
        xs = list(range(10, 250, 8))
        low = [(x, y0 + amp * math.sin(x / 34.0)) for x in xs]
        up = [(x, y - h - 10 * math.sin(x / 21.0 + 1)) for x, y in reversed(low)]
        return f'<polygon points="{pts(*(low + up))}" fill="url(#{grad})" filter="url(#velo)"/>'
    stars = ''.join(f'<circle cx="{x}" cy="{y}" r="{r}" fill="#FFFFFF" fill-opacity="{o}"/>'
                    for x, y, r, o in ((64, 120, 2.2, 0.8), (194, 116, 2.6, 0.9), (44, 150, 1.8, 0.6), (214, 150, 2, 0.7), (40, 104, 1.6, 0.6),
                                       (216, 92, 1.8, 0.6), (92, 186, 1.6, 0.5), (166, 182, 1.8, 0.6)))
    hills = ('<path d="M 18,206 L 58,176 L 84,192 L 128,170 L 170,196 L 200,180 L 240,206 L 240,240 L 18,240 Z" fill="#14205A"/>'
             '<path d="M 58,176 L 47,185 L 55,184 L 62,189 L 68,183 Z M 200,180 L 190,188 L 197,187 L 204,191 L 210,187 Z" fill="#C9D6FF"/>'
             '<path d="M 18,220 L 70,204 L 110,214 L 150,200 L 200,216 L 240,206 L 240,240 L 18,240 Z" fill="#0B1338"/>')
    inside = (sky + '<rect width="256" height="256" fill="url(#noche)"/>' + band(74, 8, 46, 'cortina1') + band(96, 6, 32, 'cortina2')
              + stars + hills)
    bezel = '<circle cx="128" cy="128" r="114"/>'
    return (relief('r', [bezel], '#B9C8F0', 8, rim='#36448A', top='#FFFFFF', bottom='#6878B8', light=0.7, dark=0.35)
            + relief('a', [lens], c, 4, shadow=False, rim='#0B1338', light=0.15, dark=0.35, inside=inside,
                     gloss=['<path d="M 44,108 A 86,86 0 0 1 112,40" fill="none" stroke="#FFFFFF" stroke-opacity="0.45" stroke-width="10" stroke-linecap="round"/>'])
            + sparkle(196, 70, 9, '#FFFFFF', 0))


def sello_fenix(c):
    flame = '<path d="{d}" transform="translate(128 132) scale({k}) translate(-128 -{y})"/>'
    outer = flame.format(d=FLAME, k=0.92, y=128)
    wings = [f'<path d="{FLAME}" transform="translate({x} 206) rotate({r}) scale(0.46) translate(-128 -246)"/>' for x, r in ((74, -34), (182, 34))]
    mid = flame.format(d=FLAME, k=0.7, y=150)
    core = flame.format(d=FLAME, k=0.48, y=176)
    embers = ''.join(f'<circle cx="{x}" cy="{y}" r="{r}" fill="#FFE27A" fill-opacity="{o}"/>' for x, y, r, o in ((36, 52, 5, 0.9), (220, 44, 4, 0.8), (46, 200, 3.5, 0.7)))
    return (relief('a', wings + [outer], '#FF6A2A', 10, top='#FFB65A', bottom='#E0301E', gloss=[shine(82, 92, 10, 30, 20)])
            + relief('b', [mid], '#FFA53A', 6, shadow=False, rim='#F0782A', top='#FFE27A', bottom='#FF8A2A', light=0.4, dark=0.15)
            + relief('k', [core], '#FFE88A', 5, shadow=False, rim='#FFB33C', top='#FFFDF0', bottom='#FFD45E', light=0.5, dark=0.1)
            + embers)


def sello_cristal(c):
    R, r = 120, 64
    tips = [(128 + R * math.cos(math.radians(-90 + 72 * k)), 128 + R * math.sin(math.radians(-90 + 72 * k))) for k in range(5)]
    vals = [(128 + r * math.cos(math.radians(-54 + 72 * k)), 128 + r * math.sin(math.radians(-54 + 72 * k))) for k in range(5)]
    star = f'<path d="{corners([q for pair in zip(tips, vals) for q in pair], 6)}"/>'
    facets = ''
    for k in range(5):
        facets += (f'<polygon points="{pts((128, 128), vals[k - 1], tips[k])}" fill="#FFE3F4"/>'
                   f'<polygon points="{pts((128, 128), tips[k], vals[k])}" fill="#E7A2F0"/>')
    facets += ''.join(f'<path d="M 128,128 L {x:.1f},{y:.1f}" stroke="#FFFFFF" stroke-opacity="0.7" stroke-width="2.5"/>' for x, y in tips + vals)
    table = f'<polygon points="{pts(*[(128 + 60 * math.cos(math.radians(-90 + 72 * k)), 128 + 60 * math.sin(math.radians(-90 + 72 * k))) for k in range(5)])}"/>'
    return (relief('a', [star], c, 10, spin=True, light=0.5, dark=0.25, rim='#9A3FA8', inside=facets)
            + plate('t', table, '#FFFFFF', '#FFD9F0', '#C06AC8', 0.25))


def sello_cometa(c):
    tail = ('<defs><linearGradient id="cola" gradientUnits="userSpaceOnUse" x1="150" y1="110" x2="10" y2="246">'
            f'<stop offset="0" stop-color="{c}"/><stop offset="0.6" stop-color="{bright(c, 0.2)}" stop-opacity="0.75"/>'
            f'<stop offset="1" stop-color="{bright(c, 0.5)}" stop-opacity="0"/></linearGradient>'
            '<linearGradient id="cola2" gradientUnits="userSpaceOnUse" x1="150" y1="110" x2="30" y2="230">'
            '<stop offset="0" stop-color="#FFFFFF"/><stop offset="1" stop-color="#FFFFFF" stop-opacity="0"/></linearGradient>'
            '<filter id="estela" x="-30%" y="-30%" width="160%" height="160%"><feGaussianBlur stdDeviation="3"/></filter>'
            '<filter id="halo" x="-40%" y="-40%" width="180%" height="180%"><feGaussianBlur stdDeviation="9"/></filter></defs>'
            '<path d="M 86,58 C 58,120 30,190 8,248 C 70,228 142,204 202,168 Z" fill="url(#cola)" filter="url(#estela)"/>'
            '<path d="M 86,58 C 58,120 30,190 8,248 C 70,228 142,204 202,168 Z" fill="url(#cola)"/>'
            f'<path d="M 82,96 C 64,140 44,186 24,232 M 120,150 C 96,178 68,206 44,236 M 170,170 C 132,196 96,214 66,232" fill="none" stroke="{deep(c, 0.45)}" stroke-opacity="0.45" stroke-width="5" stroke-linecap="round"/>'
            '<path d="M 104,96 C 84,140 62,186 40,226 C 84,206 124,188 172,156 Z" fill="url(#cola2)" fill-opacity="0.8" filter="url(#estela)"/>')
    dust = ''.join(f'<circle cx="{x}" cy="{y}" r="{r}" fill="{deep(c, 0.2)}" fill-opacity="{o}"/>'
                   for x, y, r, o in ((34, 196, 4.5, 0.7), (76, 222, 3.5, 0.6), (22, 160, 3.5, 0.5), (112, 236, 3, 0.5), (56, 176, 2.5, 0.6)))
    head = '<circle cx="144" cy="112" r="80"/>'
    halo = f'<circle cx="144" cy="112" r="90" fill="{c}" fill-opacity="0.35" filter="url(#halo)"/>'
    return (tail + dust + halo + relief('a', [head], c, 10, rim='#3A7CC0', gloss=[shine(112, 62, 26, 12, -36), dot(84, 96, 5)])
            + plate('p', '<circle cx="136" cy="122" r="60"/>', '#FFFFFF', bright(c, 0.55), deep(c, 0.5), 0.3))


# ---------------------------------------------------------------- legendarios

def metal(p, c) -> str:  # degradado de metal pulido, en bandas horizontales
    return (f'<defs><linearGradient id="{p}" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="{bright(c, 0.7)}"/>'
            f'<stop offset="0.35" stop-color="{bright(c, 0.15)}"/><stop offset="0.55" stop-color="{deep(c, 0.4)}"/>'
            f'<stop offset="0.7" stop-color="{c}"/><stop offset="1" stop-color="{bright(c, 0.35)}"/></linearGradient></defs>')


def sello_corona(c):
    tips = [(20, 66), (74, 92), (128, 30), (182, 92), (236, 66)]
    valleys = [(52, 120), (100, 112), (156, 112), (204, 120)]
    outline = [(40, 196)] + [q for pair in zip(tips, valleys + [None]) for q in pair if q] + [(216, 196)]
    body = f'<path d="{corners(outline, 8)}"/>'
    band = '<rect x="30" y="176" width="196" height="50" rx="14"/>'
    pearls = ''.join(relief(f'q{k}', [f'<circle cx="{x}" cy="{y - 8}" r="{15 if x == 128 else 12}"/>'], '#F4F1FF', 5, shadow=False, light=0.8,
                            rim='#8F7FB8', top='#FFFFFF', bottom='#C9C0EA', gloss=[dot(x - 4, y - 13, 4)]) for k, (x, y) in enumerate(tips))
    gems = (relief('g0', ['<ellipse cx="128" cy="201" rx="20" ry="15"/>'], '#FF4F6E', 4, shadow=False, rim='#9E1838', gloss=[dot(121, 195, 4)])
            + relief('g1', ['<circle cx="72" cy="201" r="11"/>'], '#3F8CFF', 4, shadow=False, rim='#1C4FA8', gloss=[dot(68, 197, 3)])
            + relief('g2', ['<circle cx="184" cy="201" r="11"/>'], '#3F8CFF', 4, shadow=False, rim='#1C4FA8', gloss=[dot(180, 197, 3)]))
    return (metal('oro', c) + relief('a', [body], c, 10, gloss=[shine(84, 132, 26, 11, -30)])
            + plate('p', '<path d="M 70,128 Q 128,112 186,128 L 180,170 Q 128,180 76,170 Z"/>', bright(c, 0.6), bright(c, 0.3), deep(c, 0.5), 0.3)
            + relief('b', [band], c, 10, fill='url(#oro)', light=0.4) + gems + pearls)


def sello_galaxia(c):
    disk = '<circle cx="128" cy="128" r="114"/>'
    arms = ''
    for k, (col, width, o) in enumerate((('#FF7AD0', 30, 0.85), ('#7FE3FF', 24, 0.75))):
        for side in (0, math.pi):
            ps = [(128 + 40 * math.exp(0.2 * t) * math.cos(t + side + k * 0.55), 128 + 40 * math.exp(0.2 * t) * math.sin(t + side + k * 0.55))
                  for t in (1.6 + i * 0.1 for i in range(0, 38))]
            arms += f'<polyline points="{pts(*ps)}" fill="none" stroke="{col}" stroke-opacity="{o}" stroke-width="{width}" stroke-linecap="round" filter="url(#neb)"/>'
            arms += f'<polyline points="{pts(*ps)}" fill="none" stroke="#FFFFFF" stroke-opacity="0.6" stroke-width="4" stroke-linecap="round" filter="url(#fino)"/>'
    stars = ''.join(f'<circle cx="{128 + d * math.cos(math.radians(a)):.1f}" cy="{128 + d * math.sin(math.radians(a)):.1f}" r="{r}" fill="#FFFFFF" fill-opacity="{o}"/>'
                    for a, d, r, o in ((-150, 96, 2.6, 0.9), (-110, 82, 1.8, 0.7), (-60, 100, 2.2, 0.85), (-20, 84, 1.8, 0.6), (20, 102, 2.6, 0.9),
                                       (60, 92, 1.8, 0.7), (100, 100, 2.2, 0.8), (140, 82, 1.8, 0.6), (180, 100, 2.2, 0.85), (210, 70, 1.6, 0.5),
                                       (250, 94, 1.8, 0.6), (300, 64, 1.4, 0.5)))
    inside = ('<defs><radialGradient id="espacio" cx="0.5" cy="0.5" r="0.5"><stop offset="0" stop-color="#4A2398"/>'
              '<stop offset="0.6" stop-color="#2A1266"/><stop offset="1" stop-color="#120836"/></radialGradient>'
              '<filter id="neb" x="-30%" y="-30%" width="160%" height="160%"><feGaussianBlur stdDeviation="7"/></filter>'
              '<filter id="fino" x="-30%" y="-30%" width="160%" height="160%"><feGaussianBlur stdDeviation="1.5"/></filter>'
              '<filter id="nucleo" x="-60%" y="-60%" width="220%" height="220%"><feGaussianBlur stdDeviation="10"/></filter></defs>'
              '<rect width="256" height="256" fill="url(#espacio)"/>' + arms + stars
              + '<defs><radialGradient id="ojo" cx="0.5" cy="0.5" r="0.5"><stop offset="0" stop-color="#1A0B45" stop-opacity="0.9"/>'
              '<stop offset="0.62" stop-color="#1A0B45" stop-opacity="0.8"/><stop offset="1" stop-color="#1A0B45" stop-opacity="0"/></radialGradient></defs>'
              '<circle cx="128" cy="128" r="100" fill="url(#ojo)"/>'
              '<circle cx="128" cy="128" r="16" fill="#C9B0FF" fill-opacity="0.3" filter="url(#nucleo)"/>')
    ring = '<circle cx="128" cy="128" r="112" fill="none" stroke="#D9C8FF" stroke-opacity="0.6" stroke-width="3"/>'
    return (relief('a', [disk], c, 8, spin=True, rim='#2C1670', light=0.3, dark=0.3, inside=inside) + ring
            + sparkle(79, 50, 8, '#FFFFFF', 0) + sparkle(177, 206, 7, '#FFFFFF', 0) + sparkle(216, 104, 5, '#E6D8FF', 0))


def supernova_nucleo(c):
    sun = '<circle cx="128" cy="128" r="110"/>'
    return relief('a', [sun], c, 10, spin=True, top='#FFFFFF', bottom='#FF8A2A', rim='#D9531E', light=0.7, dark=0.25,
                  gloss=[shine(84, 70, 40, 18, -38), dot(56, 112, 7)],
                  inside='<circle cx="128" cy="128" r="74" fill="#FFFDF2" fill-opacity="0.55" filter="url(#ablur)"/>'
                         '<defs><filter id="ablur" x="-30%" y="-30%" width="160%" height="160%"><feGaussianBlur stdDeviation="12"/></filter></defs>')


def supernova_rayos(c):
    rays = []
    for k in range(16):
        a, long = math.radians(k * 22.5), k % 2 == 0
        ro, half = (124, math.radians(8)) if long else (100, math.radians(6))
        ri = 64
        p1 = (128 + ri * math.cos(a - half), 128 + ri * math.sin(a - half))
        p2 = (128 + ro * math.cos(a), 128 + ro * math.sin(a))
        p3 = (128 + ri * math.cos(a + half), 128 + ri * math.sin(a + half))
        mid = (128 + ri * math.cos(a), 128 + ri * math.sin(a))
        light, dark = ('#FFF0A8', '#FFB02E') if long else ('#FFC27A', '#FF7A3D')
        rays.append(f'<polygon points="{pts(p1, p2, mid)}" fill="{light}"/><polygon points="{pts(mid, p2, p3)}" fill="{dark}"/>')
    shapes = [f'<polygon points="{pts((128 + 64 * math.cos(math.radians(k * 22.5) - math.radians(8 if k % 2 == 0 else 6)), 128 + 64 * math.sin(math.radians(k * 22.5) - math.radians(8 if k % 2 == 0 else 6))), (128 + (124 if k % 2 == 0 else 100) * math.cos(math.radians(k * 22.5)), 128 + (124 if k % 2 == 0 else 100) * math.sin(math.radians(k * 22.5))), (128 + 64 * math.cos(math.radians(k * 22.5) + math.radians(8 if k % 2 == 0 else 6)), 128 + 64 * math.sin(math.radians(k * 22.5) + math.radians(8 if k % 2 == 0 else 6))))}"/>' for k in range(16)]
    glow = ('<defs><filter id="aro" x="-30%" y="-30%" width="160%" height="160%"><feGaussianBlur stdDeviation="8"/></filter></defs>'
            '<circle cx="128" cy="128" r="84" fill="none" stroke="#FFE9A0" stroke-opacity="0.8" stroke-width="22" filter="url(#aro)"/>')
    return glow + relief('a', shapes, c, 5, spin=True, rim='#D9531E', light=0.3, dark=0.15, inside=''.join(rays))


def sello_bola_maestra(c):
    leaf, dark = '#4CC47A', '#1C7445'
    laurel = ''
    for side in (-1, 1):
        curve = ((128 + side * 12, 236), (128 + side * 84, 228), (128 + side * 120, 180), (128 + side * 110, 92))
        laurel += (f'<path d="M {curve[0][0]},{curve[0][1]} C {curve[1][0]},{curve[1][1]} {curve[2][0]},{curve[2][1]} {curve[3][0]},{curve[3][1]}" '
                   f'fill="none" stroke="{dark}" stroke-width="7" stroke-linecap="round"/>')
        for k in range(6):
            x, y, a = bez(*curve, 0.1 + k * 0.165)
            for out in (-1, 1):
                L = f'<ellipse cx="0" cy="0" rx="19" ry="8.5" transform="translate({x:.1f} {y:.1f}) rotate({a + out * 40:.1f}) translate(14 0)"/>'
                tone = leaf if out == -side else '#7FDB8E'
                laurel += relief(f'l{side + 1}{k}{out + 1}', [L], tone, 4, shadow=False, rim=dark, light=0.5, dark=0.2, bev=(2, 3))
    ribbon = (relief('rb', ['<path d="M 104,222 L 128,212 L 152,222 L 160,246 L 140,236 L 128,244 L 116,236 L 96,246 Z"/>'], '#FF4F6E', 6,
                     rim='#9E1838', light=0.5))
    ball = '<circle cx="128" cy="122" r="88"/>'
    star = f'<path d="{corners(star_list(128, 26, 22, 10), 3)}"/>'
    return (laurel + ribbon + metal('oro', c) + relief('a', [ball], c, 10, fill='url(#oro)', gloss=[shine(86, 66, 30, 13, -38), dot(60, 100, 6)])
            + plate('f', '<circle cx="128" cy="124" r="60"/>', '#FFFFFF', '#F2ECDA', deep(c, 0.55), 0.3)
            + relief('s', [star], c, 6, shadow=False, light=0.6, gloss=[dot(122, 20, 3)]))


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


def placa_titulo() -> str:  # la placa de un título legendario como en el juego: oscura, borde de oro y tres estrellas, con cintas
    tails = ''
    for side in (-1, 1):
        x0, x1 = 128 + side * 80, 128 + side * 116
        tails += f'<polygon points="{pts((x0, 160), (x1, 160), (x1 - side * 14, 179), (x1, 198), (x0, 198))}" fill="url(#gold2)" {s(7)}/>'
        tails += f'<polygon points="{pts((x0, 198), (x0 + side * 0.1, 206), (x0 - side * 14, 198))}" fill="#8A5A0C" {s(5)}/>'
    plate = ('<defs><linearGradient id="placa" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#4A3510"/>'
             '<stop offset="1" stop-color="#1E1403"/></linearGradient></defs>'
             f'<rect x="38" y="146" width="180" height="56" rx="28" fill="url(#placa)" stroke="{OUT}" stroke-width="15"/>'
             '<rect x="38" y="146" width="180" height="56" rx="28" fill="none" stroke="url(#gold)" stroke-width="6"/>')
    stars = ''.join(f'<polygon points="{star_pts(x, 174, 12, 5.5)}" fill="url(#gold)" {s(3)}/>' for x in (96, 128, 160))
    return tails + plate + stars + hl('M 60,156 L 196,156', 4, 0.35)


def producto_titulo(cual: str) -> str:  # iconos de los títulos de Robux: la placa con la estrella y el laurel o la corona encima
    if cual == 'leyenda':  # Leyenda Viviente: una estrella de oro dentro de un laurel
        leaf, dark = '#4CC47A', '#1C7445'
        top = ''
        for side in (-1, 1):
            curve = ((128 + side * 12, 140), (128 + side * 70, 136), (128 + side * 92, 92), (128 + side * 66, 34))
            top += f'<path d="M {curve[0][0]},{curve[0][1]} C {curve[1][0]},{curve[1][1]} {curve[2][0]},{curve[2][1]} {curve[3][0]},{curve[3][1]}" fill="none" stroke="{dark}" stroke-width="7" stroke-linecap="round"/>'
            for k in range(5):
                x, y, a = bez(*curve, 0.14 + k * 0.19)
                for out in (-1, 1):
                    top += (f'<ellipse cx="0" cy="0" rx="17" ry="7.5" transform="translate({x:.1f} {y:.1f}) rotate({a + out * 38:.1f}) translate(12 0)" '
                            f'fill="{leaf}" stroke="{dark}" stroke-width="3.5"/>')
        top += f'<polygon points="{star_pts(128, 86, 50, 22)}" fill="url(#gold)" {s(8)}/>'
        top += hl('M 116,60 L 110,82', 5, 0.6)
    else:  # Majestad del Bingo: la corona
        top = f'<g transform="translate(128 84) scale(0.66) translate(-128 -128)">{corona()}</g>'
    return (fondo() + top + placa_titulo()
            + sparkle(36, 44, 13, '#FFE9A0', 0) + sparkle(224, 60, 10, '#FFE9A0', 0) + sparkle(214, 226, 9, '#FFE9A0', 0))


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


# ---------------------------------------------------------------- potenciadores (tienda, inventario y botón de la partida)

PISTA = '#2BB8CC'  # turquesa del aro de la pista: el mismo tono que el resaltado de la casilla en el juego


def potenciador_pista() -> str:  # la pista: una lupa de aro turquesa sobre un número
    cx, cy, R = 104, 104, 70
    ring = ('tube', f'M {cx - R},{cy} A {R},{R} 0 1 0 {cx + R},{cy} A {R},{R} 0 1 0 {cx - R},{cy}', 24)
    handle = ('tube', 'M 162,162 L 220,220', 36)
    glass = f'<circle cx="{cx}" cy="{cy}" r="{R - 8}"/>'
    number = (f'<text x="{cx}" y="{cy + 23}" text-anchor="middle" font-family="Rubik" font-weight="900" font-size="64" '
              f'fill="{OUT}">27</text>')
    return (relief('mango', [handle], '#7B5CFF', gloss=[shine(186, 184, 24, 8, 45)])
            + plate('vidrio', glass, '#FFFFFF', '#CDEFF4', '#3B8C9A', 0.3) + number
            + hl(f'M {cx - 44},{cy - 8} A 44,44 0 0 1 {cx - 10},{cy - 44}', 8, 0.75)
            + relief('aro', [ring], PISTA, gloss=[shine(66, 52, 26, 10, -42), dot(44, 86, 4)])
            + sparkle(204, 48, 18, '#FFF1B0'))


def moneda(p: str, cx: float, cy: float, r: float, c: str = '#FFC53D') -> str:  # moneda de oro con una estrella
    disc = f'<circle cx="{cx}" cy="{cy}" r="{r}"/>'
    star = f'<path d="{corners(star_list(cx, cy + 2, r * 0.5, r * 0.25), 4)}"/>'
    return (relief(p, [disc], c, gloss=[shine(cx - r * 0.4, cy - r * 0.5, r * 0.36, r * 0.16, -36)])
            + f'<circle cx="{cx}" cy="{cy}" r="{r * 0.74:.1f}" fill="none" stroke="{deep(c, 0.55)}" stroke-width="5" stroke-opacity="0.8"/>'
            + relief(p + 's', [star], bright(c, 0.15), w=6, shadow=False, bev=(3, 4)))


def potenciador_x2() -> str:  # Monedas x2: dos monedas de oro y un x2 verde lima
    return moneda('mb', 152, 92, 58) + moneda('mf', 100, 128, 70) + rotulo_texto('x2', 178, 228, 88, 'url(#lime)')


def potenciador_premium() -> str:  # bonus de Roblox Premium: una moneda de oro grande y un +10% verde lima
    return moneda('pm', 116, 112, 84) + sparkle(206, 46, 16, '#FFF1B0') + rotulo_texto('+10%', 160, 236, 70, 'url(#lime)')


def amigo(p: str, cx: float, cy: float, c: str) -> str:  # cabeza y hombros de un amigo, de un solo color, sonriendo
    body = f'<path d="M {cx - 58},{cy + 116} C {cx - 60},{cy + 16} {cx + 60},{cy + 16} {cx + 58},{cy + 116} Z"/>'
    head = f'<circle cx="{cx}" cy="{cy}" r="40"/>'
    face = (f'<circle cx="{cx - 14}" cy="{cy - 2}" r="5.5" fill="{OUT}"/><circle cx="{cx + 14}" cy="{cy - 2}" r="5.5" fill="{OUT}"/>'
            f'<path d="M {cx - 15},{cy + 14} Q {cx},{cy + 27} {cx + 15},{cy + 14}" fill="none" stroke="{OUT}" stroke-width="5" stroke-linecap="round"/>')
    return (relief(p, [body], c, gloss=[shine(cx - 30, cy + 76, 18, 8, -30)])
            + relief(p + 'c', [head], bright(c, 0.22), gloss=[shine(cx - 16, cy - 22, 15, 7, -36)]) + face)


def potenciador_amigos() -> str:  # bonus de amigo: dos amigos juntos y un corazón encima
    heart = f'<path d="{HEART2}" transform="translate(128 40) scale(0.3) translate(-128 -129)"/>'
    return (amigo('am1', 88, 96, '#4FA8FF') + amigo('am2', 168, 106, '#FF7AB6')
            + relief('amc', [heart], '#FF5A6E', w=8, gloss=[shine(114, 30, 8, 4, -40)]))


def producto_pistas() -> str:  # icono del producto 3 pistas: la lupa y ×3
    return (fondo() + f'<g transform="translate(128 112) scale(0.8) translate(-128 -128)">{acabado(potenciador_pista())}</g>'
            + rotulo_texto('×3', 128, 240, 62, '#FFFFFF'))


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
    made.append(render('producto-titulo-leyenda', producto_titulo('leyenda'), 512))
    made.append(render('producto-titulo-majestad', producto_titulo('majestad'), 512))
    made.append(render('producto-pistas', producto_pistas(), 512))
    for name, draw in (('pista', potenciador_pista), ('x2', potenciador_x2), ('amigos', potenciador_amigos), ('premium', potenciador_premium)):
        made.append(render(f'potenciador-{name}', acabado(draw())))
    for name, draw in INSIGNIAS:
        made.append(render(f'insignia-{name}', draw(), 512))
    assert len(made) == 36 + 2 + len(SELLOS) + 2 + len(ESQUINAS) + 10 + 4 + len(INSIGNIAS), len(made)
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
