shader_type canvas_item;
// Cielo, montañas lejanas y suelo en pixeles exactos, con tramado. La altura del suelo viene en `perfil`.

uniform sampler2D perfil : filter_nearest, repeat_disable;
uniform sampler2D ruido : filter_nearest, repeat_enable;
uniform vec2 tam = vec2(320.0, 180.0);
uniform vec2 cam;
uniform vec2 jugador;
uniform float tiempo;
uniform float noche;                 // 0 día, 1 noche cerrada
uniform float hora;                  // 0 a 1: giro de las lunas
uniform float vision = 90.0;
uniform float ancho_zona = 2400.0;
uniform float alto = 760.0;
uniform vec3 cielo_a[4];
uniform vec3 cielo_b[4];
uniform vec3 lejos[4];
uniform vec3 suelo[4];
uniform vec3 borde[4];
uniform vec3 brillo[4];
uniform vec4 luces[8];               // x, y, radio, fuerza: árboles, fuentes de luz
uniform vec4 destello = vec4(0.0);

float bayer(vec2 p) {
	ivec2 i = ivec2(mod(p, 4.0));
	int m[16] = int[](0, 8, 2, 10, 12, 4, 14, 6, 3, 11, 1, 9, 15, 7, 13, 5);
	return (float(m[i.y * 4 + i.x]) + 0.5) / 16.0;
}

float escalon(float v, float n, float b) {
	return clamp(floor(v * n + b) / n, 0.0, 1.0);
}

float altura(float x) {
	float f = clamp(x / 8.0, 0.0, float(textureSize(perfil, 0).x) - 2.0);
	int i = int(f);
	vec2 a = texelFetch(perfil, ivec2(i, 0), 0).rg;
	vec2 c = texelFetch(perfil, ivec2(i + 1, 0), 0).rg;
	float ha = (a.r * 65280.0 + a.g * 255.0) / 65535.0;
	float hc = (c.r * 65280.0 + c.g * 255.0) / 65535.0;
	return mix(ha, hc, fract(f)) * alto;
}

void fragment() {
	vec2 s = floor(UV * tam);
	vec2 p = s + cam;
	float b = bayer(p);
	float bs = bayer(s);

	float zf = clamp(p.x / ancho_zona - 0.5, 0.0, 3.0);
	int z0 = int(floor(zf));
	float m = clamp((fract(zf) - 0.5) * 7.0 + 0.5, 0.0, 1.0);
	int z = (m > b) ? min(z0 + 1, 3) : z0;
	// El cielo cambia con la cámara, no con cada pixel
	float zc = clamp((cam.x + tam.x * 0.5) / ancho_zona - 0.5, 0.0, 3.0);
	int c0 = int(floor(zc));
	int c1 = min(c0 + 1, 3);
	float mc = smoothstep(0.30, 0.70, fract(zc));

	// --- Cielo ---
	vec3 alto_c = mix(cielo_a[c0], cielo_a[c1], mc);
	vec3 bajo_c = mix(cielo_b[c0], cielo_b[c1], mc);
	alto_c = mix(alto_c, alto_c * 0.35, noche);
	bajo_c = mix(bajo_c, mix(alto_c, bajo_c, 0.22) * 0.65, noche);
	float y = s.y / tam.y + (cam.y - 380.0) * 0.0006;
	vec3 c = mix(alto_c, bajo_c, escalon(clamp(y * 1.25 - 0.1, 0.0, 1.0), 9.0, bs));
	// Estrellas
	vec2 e = floor(s + vec2(cam.x * 0.02, cam.y * 0.02));
	float h = fract(sin(dot(e, vec2(12.9898, 78.233))) * 43758.5453);
	if (h > 0.9965 && y < 0.7) c += vec3(0.75, 0.85, 1.0) * (0.15 + 0.85 * noche) * (0.6 + 0.4 * sin(tiempo * 2.0 + h * 4000.0)) * (1.0 - y);
	// Dos lunas
	for (int k = 0; k < 2; k++) {
		float a = (hora + float(k) * 0.13) * 6.2832 - 1.5708;
		vec2 l = vec2(tam.x * 0.5 + cos(a) * tam.x * 0.42, tam.y * 0.72 + sin(a) * tam.y * 0.6);
		float r = (k == 0) ? 13.0 : 6.0;
		float dl = distance(s, floor(l));
		if (dl < r) {
			float sombra = distance(s, floor(l) + vec2(r * 0.35, r * 0.25));
			vec3 cl = (k == 0) ? vec3(1.0, 0.93, 0.80) : vec3(0.72, 0.88, 1.0);
			c = mix(cl * 0.62, cl, step(sombra, r * 0.95));
		} else {
			c += vec3(0.5, 0.55, 0.6) * escalon(clamp(1.0 - dl / (r * 3.2), 0.0, 1.0) * 0.4, 5.0, bs) * 0.5;
		}
	}
	// Montañas en tres planos
	vec3 lj = mix(lejos[c0], lejos[c1], mc) * mix(1.0, 0.50, noche);
	for (int k = 0; k < 3; k++) {
		float f = 0.10 + float(k) * 0.13;
		float x = floor(s.x + cam.x * f) + float(k) * 371.0;
		float esc = (k == 0) ? 900.0 : ((k == 1) ? 620.0 : 420.0);
		float n = texture(ruido, vec2(x / esc, 0.13 + float(k) * 0.31)).r + 0.22 * texture(ruido, vec2(x / 130.0, 0.5 + float(k) * 0.2)).r;
		float hm = tam.y * (0.42 + 0.14 * float(k)) + (0.62 - n) * (95.0 - 15.0 * float(k)) - (cam.y - 380.0) * (0.10 + 0.09 * float(k));
		if (s.y > floor(hm)) {
			vec3 cm = mix(mix(bajo_c, lj, 0.45 + 0.22 * float(k)), suelo[z], 0.16 * float(k));
			float niebla = escalon(clamp((s.y - hm) / 90.0, 0.0, 1.0), 6.0, bs);
			c = mix(cm, mix(cm, bajo_c, 0.38), niebla);
			if (s.y < floor(hm) + 1.0) c = mix(cm, bajo_c, 0.35);
		}
	}

	// --- Luz ---
	float lum = mix(0.92, 0.40, noche);
	lum += clamp(1.0 - distance(p, jugador) / vision, 0.0, 1.0) * mix(0.25, 0.95, noche);
	for (int k = 0; k < 8; k++) {
		if (luces[k].w > 0.0) lum += luces[k].w * clamp(1.0 - distance(p, luces[k].xy) / luces[k].z, 0.0, 1.0);
	}
	float fl = destello.w * clamp(1.0 - abs(distance(p, destello.xy) - destello.z) / 26.0, 0.0, 1.0);
	lum = clamp(lum + fl, 0.0, 1.35);

	// --- Suelo ---
	float g = altura(p.x + 0.5);
	float d = p.y - floor(g);
	if (d >= 0.0) {
		float det = texture(ruido, p / 96.0).r;
		float veta = texture(ruido, vec2(p.x / 260.0, (p.y - g * 0.5) / 60.0)).r;
		vec3 r = mix(borde[z] * 0.60, suelo[z], escalon(clamp(d / 34.0 + (det - 0.5) * 1.1, 0.0, 1.0), 5.0, b));
		if (veta > 0.60 && d > 10.0) r = mix(r, borde[z], 0.16);
		if (veta < 0.36 && d > 16.0) r *= 0.78;
		r *= mix(0.40, 1.15, escalon(clamp(lum, 0.0, 1.0), 6.0, b));
		float flecos = 3.0 + floor(det * 7.0);
		if (d < flecos) r = borde[z] * mix(0.50, 1.15, escalon(clamp(lum, 0.0, 1.0), 5.0, b));
		if (d < 1.0 || (d < 2.0 && det > 0.5)) r = mix(borde[z], brillo[z], 0.45) * mix(0.55, 1.15, clamp(lum, 0.0, 1.0));
		vec2 k2 = floor(p / 3.0);
		float hk = fract(sin(dot(k2, vec2(12.9898, 78.233))) * 43758.5453);
		if (hk > 0.9955 && d > 9.0) r = brillo[z] * (0.30 + 0.55 * clamp(lum, 0.0, 1.0)) * (0.7 + 0.3 * sin(tiempo * 2.0 + hk * 900.0));
		c = r;
	} else {
		c += brillo[z] * fl * 0.35;
	}
	COLOR = vec4(c, 1.0);
}
