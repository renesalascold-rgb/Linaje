#!/usr/bin/env python3
"""Genera los corales (en grises: el juego los tiñe según la zona). El ícono sale del propio juego (pruebas/fotos)."""
import os, math, random
from PIL import Image
D = os.path.join(os.path.dirname(__file__), '..', 'arte')
for v in range(4):
    random.seed(40+v); W, H = 40, 38; im = Image.new('RGBA', (W, H)); p = im.load()
    def punto(x, y, r, g):
        for j in range(-r, r+1):
            for i in range(-r, r+1):
                X, Y = round(x)+i, round(y)+j
                if i*i+j*j <= r*r+.5 and 0 <= X < W and 0 <= Y < H: p[X, Y] = (g, g, g, 255)
    def rama(x, y, a, l, n, g):
        for s in range(int(l)):
            x += math.cos(a); y += math.sin(a); a += random.uniform(-.1, .1)
            punto(x, y, 1 if n > 1 else 0, g)
        if n == 0: punto(x, y, 1, 255); return
        for k in range(2 if v % 2 else 3):
            rama(x, y, a+random.uniform(-.85, .85), l*random.uniform(.6, .85), n-1, min(255, g+34))
    if v == 2:                                    # Abanico
        for k in range(15):
            a = math.pi*(1.12+.76*k/14)
            for r in range(5, 27):
                if (r+k) % 4: punto(W/2+math.cos(a)*r*.75, H-2+math.sin(a)*r, 0, 130+r*4)
        for r in (12, 19, 26):
            for k in range(60):
                a = math.pi*(1.12+.76*k/59); punto(W/2+math.cos(a)*r*.75, H-2+math.sin(a)*r, 0, 235)
    else:
        rama(W/2, H-1, -math.pi/2, [9, 8, 0, 7][v], 3, 120)
    im.save(f'{D}/coral_{v}.png')
