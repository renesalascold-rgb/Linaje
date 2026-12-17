#!/usr/bin/env python3
"""Dibuja los sprites de las naciones en arte/naciones/. Cada cosa con color de nación lleva aparte su máscara (_c).
Sobrescribe: no lo corras si ya los cambiaste a mano. Necesita Pillow."""
import os, math, random
from PIL import Image
D = os.path.join(os.path.dirname(__file__), '..', 'arte', 'naciones'); os.makedirs(D, exist_ok=True)
H = lambda s: tuple(int(s[i:i+2], 16) for i in (0, 2, 4))+(255,)
N = H('0a0c18')
T = {1: H('8c8c8c'), 2: H('c4c4c4'), 3: H('ffffff')}     # tonos de la máscara: sombra, base y luz
class L:
    def __init__(s, w, h): s.w, s.h = w, h; s.im = Image.new('RGBA', (w, h)); s.p = s.im.load(); s.mi = Image.new('RGBA', (w, h)); s.m = s.mi.load()
    def px(s, x, y, c):
        x, y = math.floor(x+.5), math.floor(y+.5)
        if 0 <= x < s.w and 0 <= y < s.h:
            if isinstance(c, int): s.m[x, y] = T[c]; s.p[x, y] = T[c]
            else: s.p[x, y] = c; s.m[x, y] = (0, 0, 0, 0)
    def rect(s, x, y, w, h, c):
        for j in range(int(h)):
            for i in range(int(w)): s.px(x+i, y+j, c)
    def elipse(s, cx, cy, rx, ry, c, cond=None):
        for j in range(int(cy-ry)-1, int(cy+ry)+2):
            for i in range(int(cx-rx)-1, int(cx+rx)+2):
                if ((i-cx)/rx)**2+((j-cy)/ry)**2 <= 1 and (cond is None or cond(i, j)): s.px(i, j, c)
    def contorno(s, c=N):
        o = s.im.copy().load()
        for y in range(s.h):
            for x in range(s.w):
                if o[x, y][3] == 0 and any(0 <= x+a < s.w and 0 <= y+b < s.h and o[x+a, y+b][3] > 0 for a, b in ((1, 0), (-1, 0), (0, 1), (0, -1))): s.p[x, y] = c
    def guarda(s, n, mascara=False):
        s.im.save(f'{D}/{n}.png')
        if mascara: s.mi.save(f'{D}/{n}_c.png')

# ---------- Ciudades: casas, torres y edificios que crecen con el nivel ----------
MURO, MURO2, MURO3 = H('e6d6c0'), H('b8a594'), H('8a7a80')
VID, VID2, LUZ = H('4a6a94'), H('7fb4d8'), H('ffd98a')
def casa(l, x, y, w, h, t=4):
    """x, y: esquina de abajo a la izquierda. Techo del color de la nación."""
    l.rect(x, y-h+1, w, h, MURO); l.rect(x+w-max(w//3, 1), y-h+1, max(w//3, 1), h, MURO2)
    for j in range(t):
        l.rect(x-1+j*w/(2*t+1), y-h-j, w+2-2*j*w/(2*t+1), 1, 2 if j < t-1 else 3); 
    l.px(x+w, y-h, 1); l.px(x+w-1, y-h, 1)
    l.px(x+1, y-h+2, VID); l.rect(x+w//2, y-1, 1, 2, H('4a3040'))
    if w > 6: l.px(x+w-2, y-h+2, VID)
def torre(l, x, y, w, h, punta=0):
    l.rect(x, y-h+1, w, h, MURO); l.rect(x+w-max(w//3, 1), y-h+1, max(w//3, 1), h, MURO2)
    for j in range(y-h+3, y-1, 3):
        for i in range(x+1, x+w-1, 2): l.px(i, j, LUZ if (i*7+j*5) % 4 == 0 else VID)
    l.rect(x, y-h, w, 1, 3); l.rect(x, y-h+1, w, 1, 2)
    for k in range(punta): l.px(x+w//2, y-h-1-k, 1 if k < punta-1 else H('ff7a6b'))
def cristal(l, x, y, w, h, punta=3):
    for j in range(h):
        for i in range(w):
            l.px(x+i, y-j, VID2 if i < w/3 else (VID if (i+j) % 4 else H('5f86b0')))
    for j in range(2, h, 4): l.rect(x, y-j, w, 1, H('35507a'))
    l.rect(x, y-h, w, 1, 3); l.rect(x+1, y-h-1, w-2, 1, 2)
    for k in range(punta): l.px(x+w//2, y-h-2-k, MURO3 if k < punta-1 else H('ff7a6b'))
def ciudad(n, w, h, cosas):
    l = L(w, h)
    l.elipse(w/2-.5, h-6, w/2-3, 4.2, H('6a5a5c')); l.elipse(w/2-.5, h-6.6, w/2-5, 3.2, H('8a7870'))
    for f, *a in sorted(cosas, key=lambda q: q[2]): f(l, *a)
    l.contorno(); l.guarda(n, True)
ciudad('ciudad_1', 34, 24, [(casa, 6, 15, 6, 4, 3), (casa, 15, 13, 6, 4, 3), (casa, 22, 17, 6, 4, 3), (casa, 12, 19, 7, 4, 3)])
ciudad('ciudad_2', 42, 30, [(casa, 6, 20, 6, 4, 3), (casa, 13, 16, 6, 5, 3), (torre, 20, 17, 5, 11), (casa, 26, 18, 7, 5, 3), (casa, 10, 25, 7, 4, 3), (casa, 19, 25, 6, 5, 3), (casa, 29, 24, 6, 4, 3)])
ciudad('ciudad_3', 50, 38, [(casa, 6, 27, 7, 5, 3), (torre, 13, 23, 6, 14, 2), (casa, 20, 22, 6, 6, 3), (torre, 26, 24, 7, 18, 3), (casa, 34, 25, 8, 6, 4), (casa, 10, 33, 7, 5, 3), (casa, 18, 33, 8, 7, 4), (torre, 28, 32, 5, 9), (casa, 35, 32, 7, 5, 3)])
ciudad('ciudad_4', 58, 48, [(casa, 7, 36, 7, 5, 3), (torre, 14, 32, 7, 20, 3), (cristal, 22, 31, 7, 25), (torre, 30, 33, 8, 17, 2), (torre, 39, 34, 7, 13), (casa, 46, 37, 7, 5, 3), (casa, 12, 43, 8, 6, 4), (torre, 21, 43, 7, 12), (casa, 29, 43, 8, 7, 4), (torre, 38, 42, 6, 9), (casa, 45, 43, 6, 5, 3)])
ciudad('ciudad_5', 66, 60, [(torre, 8, 46, 7, 16), (cristal, 15, 43, 8, 31, 4), (torre, 23, 42, 7, 23, 2), (cristal, 31, 42, 9, 40, 6), (torre, 41, 43, 7, 28, 3), (cristal, 49, 45, 7, 20), (casa, 12, 54, 8, 6, 4), (torre, 20, 54, 7, 14), (torre, 28, 53, 8, 18), (casa, 37, 54, 8, 7, 4), (torre, 45, 54, 7, 12), (casa, 53, 53, 6, 5, 3)])

# Muralla: mitad de atrás y mitad de adelante, para meter la ciudad en medio
for parte in ('atras', 'frente'):
    l = L(78, 46)
    for k in range(720):
        a = k/720*math.tau; s = math.sin(a)
        if (s < 0) != (parte == 'atras'): continue
        x, y = 38.5+math.cos(a)*35, 26+s*13
        for j in range(6): l.px(x, y-j, H('a3b0d2') if j == 5 else (H('7884a8') if (int(x)//3+j//2) % 2 else H('66719a')))
        if int(a*35)//2 % 2 == 0: l.px(x, y-6, H('c8d2f0'))
    for k in range(8):
        a = k*math.tau/8+.39; s = math.sin(a)
        if (s < 0) != (parte == 'atras'): continue
        x, y = round(38.5+math.cos(a)*35), round(26+s*13)
        l.rect(x-2, y-10, 5, 11, H('8f9ac4')); l.rect(x+1, y-10, 2, 11, H('66719a')); l.rect(x-2, y-11, 5, 1, 3); l.rect(x-1, y-12, 3, 1, 2); l.px(x, y-7, LUZ)
    l.contorno(); l.guarda('muralla_'+parte, True)

# ---------- Edificios de la región (20x18) ----------
l = L(22, 18)
for f in range(4): l.rect(2, 6+f*3, 18, 2, H('6a4448')); l.rect(2, 5+f*3, 18, 1, H('6fcf7f') if f % 2 else H('ffd166'))
casa(l, 11, 10, 7, 5, 3); l.contorno(); l.guarda('granja', True)
l = L(22, 18)
for k in range(3):
    l.rect(2, 13-k*3, 9-k*2, 2, H('c98a5a')); l.rect(2, 14-k*3, 9-k*2, 1, H('8a5a40')); l.px(10-k*2, 13-k*3, H('f2d3a0'))
l.rect(11, 8, 9, 7, H('8a5a40')); l.rect(11, 8, 9, 1, H('54394a')); l.elipse(15.5, 12, 3, 3, H('b4c2e0')); l.px(15, 12, N)
for j in range(4): l.rect(10+j, 7-j, 11-2*j, 1, 2 if j else 1)
l.contorno(); l.guarda('aserradero', True)
l = L(22, 18); l.elipse(10.5, 11, 9, 7, H('4a5478'), lambda i, j: j < 15); l.elipse(9, 9, 6, 4.4, H('66719a'), lambda i, j: j < 15); l.elipse(8, 7, 3, 2, H('a3b0d2'))
l.rect(7, 9, 8, 6, H('8a5a40')); l.rect(8, 10, 6, 5, H('140f1e')); l.rect(9, 13, 4, 2, H('b4c2e0')); l.px(9, 12, H('ffb27a')); l.px(11, 12, H('ffb27a')); l.rect(15, 5, 1, 4, 1); l.rect(16, 5, 3, 2, 3)
l.contorno(); l.guarda('mina', True)
l = L(22, 20); l.elipse(10.5, 16, 8, 2.6, H('8a7a5c'))
for k in range(12): l.px(5+k*.42, 16-k, H('c98a5a')); l.px(16-k*.42, 16-k, H('c98a5a'))
for y in (12, 8): l.rect(6+(12-y)//3, y, 10-(12-y)//2, 1, H('8a5a40'))
l.rect(9, 3, 4, 2, 3); l.rect(10, 5, 1, 11, H('b4c2e0'))
for x, y, s in ((3, 15, 4), (17, 15, 5), (14, 17, 3)):
    for j in range(s): l.rect(x-(0 if j > s-2 else 1), y-j, 1 if j > s-2 else 2, 1, H('7df3e1') if j % 2 else H('c8fff6'))
l.contorno(); l.guarda('pozo', True)
l = L(24, 22); l.rect(3, 11, 18, 9, H('b8a594')); l.rect(3, 18, 18, 2, H('8a7a80'))
for k in range(3):
    for j in range(4): l.rect(3+k*6+j*1.4, 10-j, 6-j*1.4, 1, 2 if j else 1)
    l.rect(4+k*6, 14, 3, 2, LUZ)
for x in (5, 17): l.rect(x, 2, 3, 8, H('96523c')); l.rect(x, 2, 3, 1, H('e8d2b0')); l.rect(x, 4, 3, 1, H('e8d2b0'))
l.contorno(); l.guarda('fabrica', True)
l = L(22, 18); l.rect(3, 8, 16, 8, H('a06a4a')); l.rect(4, 10, 14, 3, H('4a3040'))
for k, c in enumerate(('ff7fa8', 'ffd166', '7df3e1', 'ff9a4a', 'a98bff')): l.rect(4+k*3, 11, 2, 2, H(c))
for x in range(2, 20):
    c = 3 if (x//3) % 2 else 1
    l.rect(x, 4, 1, 4, c); l.px(x, 8, c)
l.rect(2, 3, 18, 1, 2); l.rect(10, 0, 1, 3, MURO3); l.contorno(); l.guarda('mercado', True)
l = L(22, 20); l.rect(3, 11, 16, 7, MURO); l.rect(13, 11, 6, 7, MURO2)
for x in (5, 8, 14, 17): l.rect(x, 12, 1, 6, H('8a7a80'))
l.elipse(10.5, 10, 6, 6, 2, lambda i, j: j < 11); l.elipse(9, 8, 3, 3, 3, lambda i, j: j < 11); l.rect(10, 3, 2, 7, N)
for k in range(6): l.px(11+k*.9, 7-k, H('b4c2e0'))
l.rect(10, 14, 2, 4, H('4a3040')); l.contorno(); l.guarda('academia', True)
l = L(24, 18); l.rect(3, 7, 18, 9, H('66719a')); l.rect(3, 7, 18, 1, H('a3b0d2')); l.rect(15, 8, 6, 8, H('54607e')); l.rect(5, 10, 9, 6, H('1c1a2c'))
for y in (10, 12): l.rect(5, y, 9, 1, H('343c5a'))
l.rect(6, 14, 4, 1, LUZ); l.rect(3, 5, 18, 2, 2); l.rect(3, 4, 18, 1, 3); l.rect(18, 0, 1, 4, H('e8d2b0')); l.rect(19, 0, 4, 3, 3); l.contorno(); l.guarda('cuartel', True)
l = L(22, 20)
for x in (4, 10, 16): l.rect(x, 5, 1, 13, H('c98a5a'))
for y in (8, 13): l.rect(3, y, 15, 1, H('e0b48a'))
l.rect(5, 13, 11, 5, H('8a7a80')); l.rect(15, 1, 1, 10, H('ffd166')); l.rect(8, 1, 12, 1, H('ffd166')); l.rect(9, 2, 1, 4, H('b4c2e0')); l.rect(8, 6, 3, 2, H('b8a594')); l.contorno(); l.guarda('obra')

# ---------- Vehículos (miran a la derecha). Formas de animal: caparazones, panzas y colmillos ----------
def rueda(l, x, y, r): l.elipse(x, y, r, r, H('2a2438')); l.elipse(x, y, r*.5, r*.5, H('b4c2e0')); 
l = L(18, 13); l.elipse(8.5, 6, 6.5, 4, 2); l.elipse(8, 4.6, 4.6, 2, 3); l.rect(3, 8, 11, 1, 1); l.elipse(12, 5.4, 2, 1.6, H('bff4ff')); l.rect(13, 7, 4, 1, H('b4c2e0')); rueda(l, 4.5, 9, 2.4); rueda(l, 12.5, 9, 2.4); l.contorno(); l.guarda('rodador', True)
l = L(22, 15); l.elipse(10, 7.6, 8.6, 5, 2, lambda i, j: j < 10); l.elipse(9, 5.6, 6, 2.4, 3)
for x in (5, 9, 13): l.rect(x, 4, 1, 6, 1)
l.rect(2, 10, 17, 3, H('2a2438'))
for x in range(3, 19, 3): l.px(x, 11, H('b4c2e0')); l.px(x+1, 12, H('66719a'))
l.elipse(11, 3.4, 3, 2, 1); l.rect(13, 3, 7, 1, H('b4c2e0')); l.px(17, 7, H('bff4ff')); l.contorno(); l.guarda('blindado', True)
l = L(24, 15); l.rect(3, 9, 12, 2, 1); l.rect(3, 7, 9, 2, 2); l.rect(4, 6, 6, 1, 3)
for k in range(13): l.rect(8+k, 7-k*.42, 1, 3 if k < 10 else 4, H('8f9ac4') if k % 4 else H('c8d2f0')); l.px(8+k, 9-k*.42, H('54607e'))
rueda(l, 5.5, 11, 2.4); rueda(l, 12.5, 11, 2.4); l.contorno(); l.guarda('canon', True)
l = L(26, 19); l.elipse(12, 7, 10.5, 5.6, 2); l.elipse(11, 4.8, 7.6, 2.4, 3); l.elipse(12, 10.6, 8, 1.6, 1)
for x in (7, 12, 17): l.rect(x, 2, 1, 10, 1)
l.rect(1, 4, 3, 6, 1); l.rect(8, 14, 9, 3, H('a06a4a')); l.rect(9, 15, 7, 1, LUZ); l.px(9, 13, MURO3); l.px(15, 13, MURO3); l.rect(6, 14, 1, 3, H('b4c2e0')); l.contorno(); l.guarda('dirigible', True)
l = L(13, 9); l.rect(1, 2, 7, 4, 2); l.rect(1, 2, 7, 1, 3); l.rect(8, 3, 3, 3, MURO); l.px(10, 4, VID); l.rect(1, 6, 10, 1, H('2a2438')); l.px(3, 7, H('b4c2e0')); l.px(9, 7, H('b4c2e0')); l.contorno(); l.guarda('camion', True)

# ---------- Terreno ----------
for k, v in enumerate((('12403e', '1f6a55', '3a9c6c'), ('143a4a', '22606e', '3f95a0'), ('1c4a2c', '34783a', '62ac4a'))):
    l = L(12, 14); l.rect(5, 9, 2, 4, H('4a3040')); l.elipse(5.5, 6, 4.2, 4, H(v[0])); l.elipse(5, 5, 3.4, 2.9, H(v[1])); l.elipse(4.2, 3.8, 1.7, 1.2, H(v[2])); l.contorno(); l.guarda(f'arbol_{k}')
l = L(10, 15); l.rect(4, 11, 2, 3, H('4a3040'))
for j in range(11): l.rect(4.5-(j % 4)-j*.16, 1+j, 1+2*(j % 4)+j*.32, 1, H('22606e') if j % 4 else H('3f95a0'))
l.contorno(); l.guarda('arbol_3')
def monte(n, w, h, s):
    random.seed(s); l = L(w, h); cx = w*.48
    for j in range(h-2):
        a = j*w*.46/(h-2); b = random.uniform(-.5, .5)
        for i in range(int(cx-a), int(cx+a)+1):
            luz = i < cx-a*.15+math.sin(j*1.1+s)*1.4
            c = H('8f9ac4') if luz else H('54607e')
            if j < h*.34+math.sin(i*1.7)*1.5: c = H('f2fbff') if luz else H('b4c8e8')
            elif (i*3+j*2) % 11 == 0: c = H('7884a8') if luz else H('434d6c')
            l.px(i, 1+j, c)
    l.contorno(); l.guarda(n)
monte('monte_0', 28, 21, 1); monte('monte_1', 22, 17, 4); monte('monte_2', 16, 12, 8)
l = L(24, 9); l.elipse(11.5, 9, 10.5, 6.5, H('d8b878'), lambda i, j: j < 8); l.elipse(8.5, 8.6, 7, 4.6, H('f0d898'), lambda i, j: j < 8); l.guarda('duna')
l = L(9, 13); l.rect(4, 1, 2, 11, H('3a9c6c')); l.rect(4, 1, 1, 11, H('6fcf7f')); l.rect(1, 4, 1, 4, H('3a9c6c')); l.rect(1, 7, 3, 1, H('3a9c6c')); l.rect(7, 3, 1, 4, H('2f7a5c')); l.rect(6, 6, 2, 1, H('2f7a5c')); l.px(4, 0, H('ff9ec4')); l.contorno(); l.guarda('cactus')
l = L(20, 9); l.elipse(9.5, 9, 8.6, 6, H('4c9a68'), lambda i, j: j < 8); l.elipse(7.5, 8, 5.6, 4, H('62b478'), lambda i, j: j < 8); l.guarda('loma')
# De lejos: figuritas
def chico(n, f, pal):
    l = L(len(f[0]), len(f))
    for y, r in enumerate(f):
        for x, q in enumerate(r):
            if q != '.': l.px(x, y, H(pal[q]))
    l.guarda(n)
chico('lejos_monte', ['...w...', '..wa...', '.waab..', 'waabbb.', 'aabbbbb'], {'w': 'f2fbff', 'a': '8f9ac4', 'b': '4a5478'})
chico('lejos_arbol', ['.a.', 'aab', 'abb', '.n.'], {'a': '3a9c6c', 'b': '12403e', 'n': '4a3040'})
chico('lejos_duna', ['..aa..', 'aabbbb'], {'a': 'f0d898', 'b': 'b8965c'})
chico('lejos_pasto', ['a.a', '.a.'], {'a': '7fd08a'})
