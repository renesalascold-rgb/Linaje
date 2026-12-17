#!/usr/bin/env python3
"""Sonidos y música de las naciones. Usa las mismas piezas que generar_sonidos.py (solo su parte de arriba)."""
import os
__file__ = os.path.abspath(__file__)
exec(open(os.path.join(os.path.dirname(__file__), 'generar_sonidos.py')).read().split("guarda('toque'")[0])
rng = np.random.default_rng(31)
guarda('moneda', junta((0, tono(1320, .07, 4, (1, .5, .3))), (.06, tono(1760, .22, 4, (1, .5, .3)))), .34)
guarda('disparo', junta((0, tono(barrido(210, 60, .14), .14, 5, (1, .6, .4))), (0, .9*ruido(.12, 2600, 5))), .42)
guarda('motor', sum(ruido(.55, 420, 1.2)*.6+tono(barrido(58, 92, .55), .55, 1.2, (1, .8, .5, .3)) for _ in (0,))*(1+.5*np.sign(np.sin(2*np.pi*17*t(.55)))), .5)
guarda('noticia', junta(*[(d, tono(f, .16, 4, (1, .2, .3, .1))) for d, f in ((0, 587), (.1, 587), (.2, 784), (.36, 698))]), .42)
guarda('invento', junta(*[(i*.07, tono(f, .7, 4, (1, .3, .2))) for i, f in enumerate((523, 659, 784, 988, 1175, 1568))], (0, .2*ruido(.5, 5200, 3))), .5)

# Música: máquina de ritmo suave con pistones, bajo caminante, arpegio y una melodía de metal apagado
rng = np.random.default_rng(37)
S = 64; n = R*S; y = np.zeros(n)
def suma(i, s): np.add.at(y, (np.arange(len(s))+int(i*R)) % n, s)
def metal(f, s):
    x = t(s); fase = 2*np.pi*f*x+.02*np.sin(2*np.pi*5*x); b = np.minimum(x/.06, 1)*np.minimum((s-x)/.1, 1)
    return sum(np.sin(fase*k)*(b**(.6+k*.35))/k**1.5 for k in range(1, 7))*b
bombo = tono(barrido(120, 52, .2), .2, 5, (1, .3)); piston = ruido(.07, 5200, 7); golpe = junta((0, .6*ruido(.1, 2400, 6)), (0, tono(190, .08, 6)))
P = .5; ac = [(110, 131, 165, 196), (87, 131, 175, 220), (131, 165, 196, 247), (98, 123, 147, 196)]
for c in range(32):
    a = ac[(c//2) % 4]; o = c*4*P
    for q in (0, 2, 2.5): suma(o+q*P, .17*bombo)
    for q in (1, 3): suma(o+q*P, .055*golpe)
    for q in range(8): suma(o+q*P/2, (.016 if q % 2 else .026)*piston)
    for q, m in ((0, 1), (1, 1), (1.5, 1.5), (2, 1), (3, 1.335), (3.5, 1.5)): suma(o+q*P, .10*tono(a[0]/(1 if a[0] < 100 else 2)*m, .42, 3, (1, .5, .25)))
    if (c//8) % 4 != 0:
        for q in range(8): suma(o+q*P/2, .024*tono(a[(0, 2, 1, 3, 2, 1, 3, 2)[q]]*2, .3, 5, (1, .2, .3)))
    x = t(2.4); e = np.sin(np.linspace(0, np.pi, len(x)))
    for f in a: suma(o, .016*e*(np.sin(2*np.pi*f*x)+.4*np.sin(2*np.pi*f*1.005*x)))
esc = (440, 523, 587, 659, 784, 880); p = 1; i = 16.
while i < S-1.5:
    if int(i/8) % 3 == 2: i += 2; continue
    d = rng.choice([.5, .5, 1., 1.5]); p = int(np.clip(p+rng.integers(-2, 3), 0, 5)); suma(i, .050*metal(esc[p], d*.92)); suma(i+.375, .016*metal(esc[p], d*.9)); i += d
y = y/np.abs(y).max()*.7
with wave.open('/tmp/nacion.wav', 'wb') as w: w.setnchannels(1); w.setsampwidth(2); w.setframerate(R); w.writeframes((y*32767).astype('<i2').tobytes())
subprocess.run(['ffmpeg', '-y', '-loglevel', 'error', '-i', '/tmp/nacion.wav', '-c:a', 'libvorbis', '-q:a', '3', f'{D}/nacion.ogg'], check=True)
