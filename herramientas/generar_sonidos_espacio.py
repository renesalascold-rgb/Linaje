#!/usr/bin/env python3
"""Sonidos y música del espacio. Usa las mismas piezas que generar_sonidos.py (solo su parte de arriba)."""
import os
__file__ = os.path.abspath(__file__)
exec(open(os.path.join(os.path.dirname(__file__), 'generar_sonidos.py')).read().split("guarda('toque'")[0])
rng = np.random.default_rng(53)
guarda('tiro_nave', junta((0, tono(barrido(1500, 520, .09), .09, 6, (1, .4, .2))), (0, .25*ruido(.05, 6000, 8))), .30)
x = t(1.3); sube = np.sin(2*np.pi*np.cumsum(np.geomspace(90, 1400, len(x)))/R)*np.minimum(x/.6, 1)*np.exp(-3*np.maximum(x-.9, 0))
guarda('salto_luz', junta((0, .7*sube), (0, .35*ruido(1.3, 2200, 1.2)), (.9, tono(1760, .4, 5, (1, .5, .2)))), .5)

# Música: pads lentos que respiran, un bajo muy grave, campanitas que caen como estrellas y un pulso suave
rng = np.random.default_rng(59)
S = 72; n = R*S; y = np.zeros(n)
def suma(i, s): np.add.at(y, (np.arange(len(s))+int(i*R)) % n, s)
def campana(f, s):
    x = t(s); b = np.exp(-4.5*x/s)*np.minimum(x/.004, 1)
    return (np.sin(2*np.pi*f*x)+.45*np.sin(2*np.pi*f*2.76*x)*np.exp(-9*x)+.2*np.sin(2*np.pi*f*5.4*x)*np.exp(-15*x))*b
ac = [(110, 165, 220, 277), (98, 147, 196, 247), (123, 185, 247, 294), (92.5, 139, 185, 233)]
D_AC = 9.0
for c in range(8):
    a = ac[c % 4]; o = c*D_AC
    x = t(D_AC+1.5); e = np.sin(np.linspace(0, np.pi, len(x)))**1.6
    for k, f in enumerate(a):
        suma(o, .035*e*(np.sin(2*np.pi*f*x+.5*np.sin(2*np.pi*.15*x+k))+.5*np.sin(2*np.pi*f*1.004*x)+.25*np.sin(2*np.pi*f*2*x)))
    suma(o, .07*e*np.sin(2*np.pi*a[0]/2*x)*(1+.3*np.sin(2*np.pi*.5*x)))
    for q in range(int(D_AC/1.5)):
        suma(o+q*1.5, .05*tono(barrido(70, 48, .3), .3, 6, (1, .2)))
esc = (440, 494, 554, 659, 740, 880, 988, 1109)
i = 4.0; p = 3
while i < S-2:
    d = rng.choice([.75, .75, 1.5, 2.25, 3.0]); p = int(np.clip(p+rng.integers(-2, 3), 0, len(esc)-1))
    suma(i, .055*campana(esc[p], 2.4)); suma(i+.375, .02*campana(esc[p]*2, 1.6)); i += d
for k in range(40):
    suma(rng.uniform(0, S), .012*campana(rng.choice(esc)*2, 1.2))
y = y/np.abs(y).max()*.7
with wave.open('/tmp/espacio.wav', 'wb') as w: w.setnchannels(1); w.setsampwidth(2); w.setframerate(R); w.writeframes((y*32767).astype('<i2').tobytes())
subprocess.run(['ffmpeg', '-y', '-loglevel', 'error', '-i', '/tmp/espacio.wav', '-c:a', 'libvorbis', '-q:a', '3', f'{D}/espacio.ogg'], check=True)
