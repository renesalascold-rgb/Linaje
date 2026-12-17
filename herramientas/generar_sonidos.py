#!/usr/bin/env python3
"""Genera los sonidos de sonido/. Sobrescribe: no lo corras si ya los cambiaste a mano. Necesita numpy y ffmpeg."""
import os, subprocess, wave
import numpy as np
D = os.path.join(os.path.dirname(__file__), '..', 'sonido'); R = 22050
rng = np.random.default_rng(3)
def t(s): return np.arange(int(R*s))/R
def env(n, a=.005, c=3.): x = np.linspace(0, 1, n); return np.minimum(np.arange(n)/(R*a), 1)*np.exp(-c*x)*np.minimum(1, (1-x)*12)
def tono(f, s, c=4., arm=(1, .3, .12)):
    x = t(s); f = np.full(len(x), f, float) if np.isscalar(f) else f
    fase = 2*np.pi*np.cumsum(f)/R
    return sum(a*np.sin(fase*(k+1)) for k, a in enumerate(arm))*env(len(x), c=c)
def ruido(s, corte, c=4.):
    x = rng.standard_normal(int(R*s)); k = np.exp(-2*np.pi*corte/R); y = np.empty_like(x); a = 0.
    for i, v in enumerate(x): a = a*k + v*(1-k); y[i] = a
    return y/np.abs(y).max()*env(len(x), c=c)
def barrido(a, b, s): return np.geomspace(a, b, int(R*s))
def junta(*l):
    n = max(int(R*d)+len(x) for d, x in l); y = np.zeros(n)
    for d, x in l: i = int(R*d); y[i:i+len(x)] += x
    return y
def guarda(n, y, v=.8):
    y = (y/np.abs(y).max()*v*32767).astype('<i2')
    with wave.open(f'{D}/{n}.wav', 'wb') as w: w.setnchannels(1); w.setsampwidth(2); w.setframerate(R); w.writeframes(y.tobytes())
guarda('toque', tono(660, .07, 5), .4)
guarda('brote', tono(barrido(620, 980, .09), .09, 4), .42)
guarda('comer', junta((0, tono(barrido(420, 150, .13), .13, 3)), (.05, .5*ruido(.1, 1800))), .7)
guarda('impulso', ruido(.32, 900, 3)*np.sin(np.linspace(0, np.pi, int(R*.32))), .4)
guarda('golpe', junta((0, tono(barrido(240, 70, .28), .28, 4, (1, .6, .4))), (0, .7*ruido(.18, 2500))), .8)
guarda('embestida', junta((0, tono(barrido(180, 90, .16), .16, 4)), (0, .5*ruido(.08, 3500))), .65)
guarda('alarma', junta((0, tono(392, .14, 3)), (.13, tono(311, .24, 3))), .5)
guarda('lista', junta(*[(i*.08, tono(f, .35, 4)) for i, f in enumerate((523, 659, 784))]), .5)
guarda('evolucion', junta(*[(i*.09, tono(f, .9, 4)) for i, f in enumerate((262, 330, 392, 494, 587, 784))], (0, .35*ruido(1.1, 700, 2))), .7)
guarda('muerte', junta(*[(i*.17, tono(f, .8, 4)) for i, f in enumerate((392, 330, 262, 196))]), .6)
guarda('fuente', junta(*[(i*.12, tono(f, 1.5, 4, (1, .5, .2))) for i, f in enumerate((294, 440, 587, 740, 880))]), .6)
guarda('antiguo', junta((0, tono(barrido(70, 44, 2.4), 2.4, 2, (1, .7, .5, .3))), (.3, .3*ruido(2., 200, 2))), .9)
guarda('don_destello', junta((0, tono(barrido(900, 1700, .3), .3, 3)), (0, .4*ruido(.2, 6000))), .55)
guarda('don_esporas', ruido(.8, 500, 3), .6)
guarda('don_remolino', tono(160+120*np.sin(np.linspace(0, 30, int(R*1.2))), 1.2, 2), .5)
x = t(.45); guarda('don_descarga', np.sign(np.sin(2*np.pi*95*x))*rng.uniform(.2, 1, len(x))*env(len(x), c=4), .6)

# Tierra
guarda('salto', tono(barrido(210, 430, .16), .16, 4), .4)
guarda('aterriza', junta((0, tono(barrido(130, 70, .1), .1, 4)), (0, .5*ruido(.07, 1200))), .4)
guarda('mordida', junta((0, .8*ruido(.05, 4200)), (.045, tono(barrido(300, 160, .07), .07, 4, (1, .5, .3)))), .55)
def voz(f, s, formantes, vib=5.5):
    """Una vocal sencilla: armónicos con dos resonancias y vibrato."""
    x = t(s); fr = f*(1+.011*np.sin(2*np.pi*vib*x)*np.minimum(x/.12, 1)); fase = 2*np.pi*np.cumsum(fr)/R; y = 0
    for k in range(1, 16):
        g = sum(a*np.exp(-((f*k-c)/w)**2) for c, w, a in formantes)+.02
        y = y+g*np.sin(fase*k)
    return y*env(len(x), .03, 2.2)
guarda('canto', voz(330, .55, ((620, 190, 1), (1080, 220, .6), (2500, 300, .16))), .6)
guarda('responde', voz(495, .5, ((430, 160, 1), (1900, 320, .4)), 7), .42)
guarda('unirse', junta(*[(i*.1, tono(f, .7, 4, (1, .4, .15))) for i, f in enumerate((330, 415, 495, 660))]), .55)

# Música: acordes largos y gotas sueltas, en bucle sin corte
S = 48; n = R*S; y = np.zeros(n)
def suma(i, s):
    idx = (np.arange(len(s))+int(i*R)) % n; np.add.at(y, idx, s)
ac = [(110, 165, 220, 277), (98, 147, 220, 294), (87.3, 131, 196, 262), (98, 147, 196, 247)]
for k in range(8):
    d = 9.; x = t(d); e = np.sin(np.linspace(0, np.pi, len(x)))**1.2
    for f in ac[k % 4]:
        for des in (-.35, .3): suma(k*6, .055*e*(np.sin(2*np.pi*(f+des)*x)+.25*np.sin(4*np.pi*(f+des)*x)))
esc = (440, 494, 587, 659, 880, 988)
for k in range(26):
    f = esc[rng.integers(6)]; a = .05*rng.uniform(.5, 1); i = rng.uniform(0, S)
    for e in range(4): suma(i+e*.42, a*.5**e*tono(f, 1.2, 5, (1, .15)))
y = y/np.abs(y).max()*.7
with wave.open('/tmp/mar.wav', 'wb') as w: w.setnchannels(1); w.setsampwidth(2); w.setframerate(R); w.writeframes((y*32767).astype('<i2').tobytes())
subprocess.run(['ffmpeg', '-y', '-loglevel', 'error', '-i', '/tmp/mar.wav', '-c:a', 'libvorbis', '-q:a', '3', f'{D}/mar.ogg'], check=True)

# Tribu (con su propia semilla, para no cambiar los demás sonidos)
rng = np.random.default_rng(11)
guarda('talar', junta((0, tono(barrido(330, 190, .06), .06, 5, (1, .5, .4))), (0, .7*ruido(.05, 3000))), .4)
guarda('picar', junta((0, tono(1250, .09, 6, (1, .6, .5))), (0, .6*ruido(.04, 6000))), .32)
guarda('construir', junta(*[(i*.11, junta((0, tono(barrido(240+30*i, 150, .08), .08, 5, (1, .5, .4))), (0, .5*ruido(.05, 2500)))) for i in range(3)]), .5)
guarda('nace', junta((0, tono(barrido(500, 900, .12), .12, 3)), (.12, tono(barrido(700, 1150, .14), .14, 3))), .4)
guarda('tambor', junta((0, tono(barrido(170, 85, .22), .22, 5, (1, .4, .15))), (0, .35*ruido(.04, 1800))), .6)
guarda('tambor_guerra', junta(*[(d, junta((0, tono(barrido(120, 62, .34), .34, 4, (1, .5, .25))), (0, .4*ruido(.06, 1400)))) for d in (0, .26, .39, .78, 1.04, 1.17)]), .85)
rng = np.random.default_rng(3)

# Música de tierra: pulso suave, bajo y una melodía pentatónica que respira
S = 48; n = R*S; y = np.zeros(n)
ac = [(110, 165, 220, 262), (131, 196, 262, 330), (98, 147, 196, 294), (110, 165, 247, 330)]
for k in range(8):
    d = 9.; x = t(d); e = np.sin(np.linspace(0, np.pi, len(x)))**1.2
    for f in ac[k % 4]:
        for des in (-.3, .35): suma(k*6, .04*e*(np.sin(2*np.pi*(f+des)*x)+.2*np.sin(4*np.pi*(f+des)*x)))
    for b in range(8):
        f = ac[k % 4][0]*(1 if b % 4 else .5)*(1.5 if b % 4 == 3 else 1)
        suma(k*6+b*.75, .085*tono(f, .5, 5, (1, .35, .1)))
        if b % 2: suma(k*6+b*.75, .018*ruido(.09, 5200, 6))
mel = (440, 523, 587, 659, 784, 880); p = 2
for k in range(44):
    if rng.random() < .42: continue
    p = int(np.clip(p+rng.integers(-2, 3), 0, 5))
    for e in range(3): suma(k*S/44+e*.375, .062*.45**e*tono(mel[p], .9, 4.5, (1, .25, .08)))
y = y/np.abs(y).max()*.7
with wave.open('/tmp/tierra.wav', 'wb') as w: w.setnchannels(1); w.setsampwidth(2); w.setframerate(R); w.writeframes((y*32767).astype('<i2').tobytes())
subprocess.run(['ffmpeg', '-y', '-loglevel', 'error', '-i', '/tmp/tierra.wav', '-c:a', 'libvorbis', '-q:a', '3', f'{D}/tierra.ogg'], check=True)

# Música de la tribu: tambores de mano, un bajo redondo y flauta
rng = np.random.default_rng(21)
S = 48; n = R*S; y = np.zeros(n)
def flauta(f, s):
    x = t(s); v = f*(1+.006*np.sin(2*np.pi*5*x)*np.minimum(x/.2, 1)); fase = 2*np.pi*np.cumsum(v)/R
    e = np.minimum(x/.05, 1)*np.minimum((s-x)/.09, 1)
    return (np.sin(fase)+.18*np.sin(2*fase)+.06*np.sin(3*fase))*e
golpe = tono(barrido(150, 78, .25), .25, 5, (1, .35, .12)); palma = ruido(.05, 3800, 6)
P = .375
for c in range(32):
    for q, v in ((0, 1), (1.5, .55), (2, .8), (3, .5)): suma((c*4+q)*P, .20*v*golpe)
    for q in (1, 2.5, 3.5): suma((c*4+q)*P, .030*palma)
    f = (98, 98, 131, 110)[(c//2) % 4]; suma(c*4*P, .13*tono(f, 1.1, 3, (1, .4, .1))); suma((c*4+2.5)*P, .08*tono(f*1.5, .6, 4, (1, .3)))
esc = (392, 440, 523, 587, 659, 784); p = 2; i = 0.
while i < S-2:
    if int(i/6) % 4 == 3: i += 1.5; continue
    d = rng.choice([.375, .75, .75, 1.125]); p = int(np.clip(p+rng.integers(-2, 3), 0, 5)); suma(i, .075*flauta(esc[p], d*.95)); suma(i+.28, .02*flauta(esc[p], d*.9)); i += d
for k in range(8):
    x = t(7.); e = np.sin(np.linspace(0, np.pi, len(x)))
    for f in ((196, 247, 294), (196, 262, 330), (220, 262, 330), (196, 247, 294))[k % 4]: suma(k*6, .022*e*np.sin(2*np.pi*f*x))
y = y/np.abs(y).max()*.7
with wave.open('/tmp/tribu.wav', 'wb') as w: w.setnchannels(1); w.setsampwidth(2); w.setframerate(R); w.writeframes((y*32767).astype('<i2').tobytes())
subprocess.run(['ffmpeg', '-y', '-loglevel', 'error', '-i', '/tmp/tribu.wav', '-c:a', 'libvorbis', '-q:a', '3', f'{D}/tribu.ogg'], check=True)
