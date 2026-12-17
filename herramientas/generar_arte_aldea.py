#!/usr/bin/env python3
"""Dibuja los sprites de la aldea en arte/aldea/. Sobrescribe: no lo corras si ya los cambiaste a mano. Necesita Pillow."""
import os, math, random
from PIL import Image
D = os.path.join(os.path.dirname(__file__), '..', 'arte', 'aldea'); os.makedirs(D, exist_ok=True)
H = lambda s: tuple(int(s[i:i+2], 16) for i in (0, 2, 4))+(255,)
N = H('0a0c18')
class L:
    def __init__(s, w, h): s.w, s.h = w, h; s.im = Image.new('RGBA', (w, h)); s.p = s.im.load()
    def px(s, x, y, c):
        x, y = math.floor(x+.5), math.floor(y+.5)
        if 0 <= x < s.w and 0 <= y < s.h: s.p[x, y] = c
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
    def guarda(s, n): s.im.save(f'{D}/{n}.png')
def copa(l, cx, cy, r, cols, seed):
    random.seed(seed); b = [(cx, cy, r)]+[(cx+math.cos(a)*r*.62, cy+math.sin(a)*r*.42, r*random.uniform(.5, .68)) for a in [k*math.tau/6+random.random() for k in range(6)]]
    for x, y, q in b: l.elipse(x, y, q, q*.86, cols[0])
    for x, y, q in b: l.elipse(x-.6, y-1.4, q*.80, q*.66, cols[1])
    for x, y, q in b[1:]: l.elipse(x-1, y-2.4, q*.46, q*.36, cols[2])
    for k in range(7):
        a = random.random()*math.tau; l.px(cx+math.cos(a)*r*.8, cy-1+math.sin(a)*r*.6, cols[3])
verdes = [('12403e', '1f6a55', '3a9c6c', '9dffb0'), ('143a4a', '22606e', '3f95a0', '9df6ff'), ('3a2a55', '5d3f80', '8f62b4', 'ffc2f4'), ('1c4a2c', '34783a', '62ac4a', 'e2ff8a')]
for k, v in enumerate(verdes):
    l = L(28, 34); l.rect(12, 22, 4, 10, H('4a3040')); l.rect(12, 22, 1, 10, H('6d4a56')); l.px(11, 31, H('4a3040')); l.px(16, 31, H('4a3040'))
    copa(l, 13.5, 13.5, 9.2, [H(c) for c in v], 30+k); l.contorno(); l.guarda(f'arbol_{k}')
l = L(12, 10); l.elipse(5.5, 6, 4, 2.6, H('4a3040')); l.elipse(5.5, 4, 4, 2.2, H('b98a68')); l.elipse(5.5, 4, 2, 1, H('8a6050')); l.contorno(); l.guarda('tocon')
l = L(22, 18); copa(l, 10.5, 9, 6.6, [H(c) for c in ('1d4a34', '2f7a4c', '58ad5c', 'b7ff8a')], 5); l.contorno(); l.guarda('arbusto')
for k in range(3):
    random.seed(60+k); l = L(22, 18); r = 6.5+k*.6
    l.elipse(10.5, 10, r+1, r*.72, H('3a4262')); l.elipse(9.8, 8.6, r*.86, r*.56, H('66719a')); l.elipse(8.6, 7.2, r*.5, r*.3, H('a3b0d2'))
    for q in range(3):
        x = 6+q*4+random.randint(-1, 1); y = 9+random.randint(-1, 2); l.px(x, y, H('c6f2ff')); l.px(x, y-1, H('8fd8ff'))
    l.contorno(); l.guarda(f'roca_{k}')
def choza(n, t):
    """Choza redonda de ramas: techo en cono con vetas."""
    l = L(36, 34); l.rect(8, 19, 20, 11, H('6d5060')); l.rect(8, 19, 20, 2, H('3d2c3c')); l.elipse(17.5, 29, 10, 3, H('6d5060'))
    for x in range(9, 28, 4): l.rect(x, 20, 1, 10, H('54394a'))
    l.rect(15, 22, 6, 9, H('1c1424')); l.rect(15, 22, 6, 1, H('ffcf7a')); l.px(17, 26, H('ffb35a')); l.px(18, 27, H('ff8f4a'))
    c = [H(x) for x in t]
    for y in range(20):
        w = 2+y*.78
        for x in range(int(-w), int(w)+1):
            v = c[1] if x < w*.35 else c[0]
            if (x*2+y) % 7 == 0: v = c[0]
            if x < -w*.45 and (x+y) % 3: v = c[2]
            l.px(17.5+x, 2+y, v)
    for x in range(-16, 17, 3): l.px(17.5+x, 22, c[1])
    l.rect(17, 0, 2, 3, H('6d5060')); l.contorno(); l.guarda(n)
choza('choza', ('a0603c', 'd08a4e', 'f2b86a'))
for k, t in enumerate((('2f7a5c', '4fae7c', '8fe0a8'), ('a04a74', 'd8749c', 'ffb0cc'), ('96382f', 'cf5a48', 'ff9078'), ('56409c', '8065d0', 'b49cff'), ('2c6496', '4a94cc', '8fd0ff'), ('b0642a', 'e08c3c', 'ffc078'), ('a08a3c', 'd4bc5c', 'ffec9c'))): choza(f'choza_{k}', t)
l = L(38, 36); l.rect(6, 15, 26, 17, H('8a5a40')); l.rect(6, 15, 26, 2, H('54394a'))
for x in range(8, 32, 5): l.rect(x, 17, 1, 15, H('6a4234'))
l.rect(14, 20, 10, 12, H('2a1a24')); l.rect(15, 24, 8, 8, H('e8b45a')); l.elipse(18.5, 24, 3.6, 2, H('ffd98a'))
for y in range(13):
    w = 8+y*.75
    for x in range(int(-w), int(w)+1): l.px(18.5+x, 3+y, H('c8794a') if (y % 4) and x < w*.4 else H('96523c'))
l.rect(10, 2, 18, 2, H('e8a066')); l.contorno(); l.guarda('granero')
for k in range(3):
    l = L(46, 32); l.rect(2, 4, 42, 25, H('4a3040'))
    for f in range(4):
        y = 7+f*6; l.rect(3, y, 40, 3, H('6a4448')); l.rect(3, y, 40, 1, H('8a5c50'))
        for x in range(6, 42, 6):
            g = H('58ad5c')
            if k == 0: l.px(x, y-1, g)
            elif k == 1: l.rect(x-1, y-3, 3, 3, g); l.px(x, y-4, H('9dffb0'))
            else: l.rect(x-1, y-4, 3, 4, H('3a8a4c')); l.rect(x-1, y-5, 3, 2, H('ffd166')); l.px(x, y-6, H('fff3b0'))
    for x in range(1, 45, 7): l.rect(x, 1, 2, 5, H('b98a68')); l.rect(x, 26, 2, 5, H('b98a68'))
    l.rect(1, 3, 43, 1, H('8a6050')); l.rect(1, 28, 43, 1, H('8a6050')); l.contorno(); l.guarda(f'huerto_{k}')
l = L(38, 34); l.rect(5, 12, 28, 18, H('54607e')); l.rect(5, 12, 28, 2, H('343c5a'))
for y in range(16, 30, 4):
    for x in range(6+(y//4 % 2)*3, 32, 6): l.rect(x, y, 5, 3, H('6d7a9c'))
l.rect(9, 18, 9, 12, H('2a1a24')); l.elipse(13.5, 25, 3, 3, H('ff8f4a')); l.elipse(13.5, 26, 1.6, 1.8, H('ffe08a'))
for y in range(11):
    for x in range(-17, 18): l.px(18.5+x, 2+y, H('3f7f93') if (x+y*2) % 6 else H('2c5c74'))
l.rect(2, 2, 34, 1, H('7dc3d0')); l.rect(26, 0, 4, 5, H('343c5a')); l.rect(22, 22, 8, 2, H('b98a68')); l.rect(25, 18, 2, 4, H('b98a68')); l.rect(23, 17, 6, 2, H('a3b0d2')); l.contorno(); l.guarda('taller')
l = L(50, 38); l.elipse(24.5, 20, 22, 15, H('2c3458')); l.elipse(24.5, 20, 19, 12.5, H('3d4674')); l.elipse(24.5, 20, 12, 7.6, H('2c3458')); l.elipse(24.5, 20, 10, 6, H('574a8a'))
for k in range(8):
    a = k*math.tau/8+.2; x, y = 24.5+math.cos(a)*20, 19+math.sin(a)*13
    l.rect(x-2, y-6, 4, 8, H('8f9ac4')); l.rect(x-2, y-6, 1, 8, H('c8d2f0')); l.px(x, y-3, H('ffa8e0')); l.px(x, y-2, H('ffa8e0'))
l.contorno(); l.guarda('circulo')
l = L(24, 46)
for x in (5, 17): l.rect(x, 16, 2, 27, H('8a5a40'))
for y in (22, 31, 39): l.rect(5, y, 14, 1, H('6a4234'))
for q in range(9): l.px(6+q*1.3, 22+q, H('6a4234')); l.px(18-q*1.3, 31+q, H('6a4234'))
l.rect(3, 12, 18, 6, H('b98a68')); l.rect(3, 12, 18, 1, H('e0b48a')); l.rect(3, 17, 18, 1, H('6a4234'))
for y in range(8):
    w = 1+y*1.3
    for x in range(int(-w), int(w)+1): l.px(11.5+x, 2+y, H('cf5a48') if x < w*.3 else H('96382f'))
l.rect(8, 10, 2, 2, H('ffe08a')); l.rect(14, 10, 2, 2, H('ffe08a')); l.contorno(); l.guarda('torre')

l = L(38, 34); l.rect(5, 14, 28, 17, H('6a4234'))
for x in range(5, 33, 4): l.rect(x, 12, 3, 19, H('8a5a40')); l.rect(x, 12, 1, 19, H('b07a54')); l.px(x+1, 11, H('8a5a40'))
l.rect(14, 19, 10, 12, H('1c1424')); l.rect(15, 20, 8, 1, H('ff8f4a'))
for y in range(9):
    w = 10+y*.95
    for x in range(int(-w), int(w)+1): l.px(18.5+x, 3+y, H('96382f') if (x+y*2) % 5 else H('6d2a2c'))
for a, b in ((8, 1), (28, 1)): l.rect(a, b, 1, 12, H('e8d2b0')); l.rect(a+1, b, 5, 4, H('ff7a6b'))
l.rect(17, 21, 4, 5, H('b4c2e0')); l.px(18, 26, H('b4c2e0')); l.px(19, 26, H('8f9ac4')); l.contorno(); l.guarda('cuartel')
l = L(34, 32); l.elipse(16.5, 22, 13, 8, H('3f6f5c')); l.elipse(16.5, 19, 13, 9, H('5c9a78')); l.elipse(14, 16, 9, 5.5, H('8fd0a0'))
for k in range(9): a = k*math.tau/9; l.px(16.5+math.cos(a)*11, 20+math.sin(a)*7, H('ffa8e0'))
l.rect(12, 20, 9, 10, H('1c1424')); l.rect(13, 21, 7, 1, H('ffcf7a')); l.rect(15, 5, 4, 10, H('eafff8')); l.rect(12, 8, 10, 4, H('eafff8')); l.rect(16, 6, 2, 8, H('ff7fa8')); l.rect(13, 9, 8, 2, H('ff7fa8')); l.contorno(); l.guarda('curandero')
