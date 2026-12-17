shader_type canvas_item;
// Un mundo redondo en pixeles exactos. Se pinta en un cuadrado de `lado` pixeles.

uniform sampler2D ruido : filter_nearest, repeat_enable;
uniform float lado = 64.0;
uniform float radio = 20.0;
uniform float tiempo;
uniform float semilla;
uniform vec2 sol = vec2(-1.0, 0.0);  // Hacia dónde está la estrella
uniform float luz = 1.0;
uniform int tipo = 0;                // 0 océano, 1 selva, 2 rocoso, 3 desierto, 4 helado, 5 volcán, 6 gas, 7 muerto
uniform vec3 a : source_color;
uniform vec3 b : source_color;
uniform vec3 c : source_color;
uniform float agua = 0.5;
uniform float hielo = 0.0;
uniform float verde = 0.0;
uniform float aire = 0.5;
uniform float ciudades = 0.0;
uniform float anillo = 0.0;

float bayer(vec2 p) {
	ivec2 i = ivec2(mod(p, 4.0));
	int m[16] = int[](0, 8, 2, 10, 12, 4, 14, 6, 3, 11, 1, 9, 15, 7, 13, 5);
	return (float(m[i.y * 4 + i.x]) + 0.5) / 16.0;
}

float escalon(float v, float n, float t) {
	return clamp(floor(v * n + t) / n, 0.0, 1.0);
}

void fragment() {
	vec2 q = floor(UV * lado);
	vec2 p = q - floor(lado * 0.5) + 0.5;
	float t = bayer(q);
	float d = length(p) / radio;
	vec4 sale = vec4(0.0);
	// Anillo: la mitad de atrás primero
	float an = length(vec2(p.x, p.y * 3.1 - p.x * 0.5)) / radio;
	float banda = step(1.35, an) * step(an, 1.95) * step(0.42, texture(ruido, vec2(an * 0.9, semilla * 0.1)).r) * anillo;
	bool delante = p.y * 3.1 - p.x * 0.5 > 0.0;
	if (banda > 0.5 && (!delante || d > 1.0)) sale = vec4(mix(b, c, escalon(an - 1.2, 3.0, t)) * (0.45 + 0.5 * luz), 1.0);
	if (d <= 1.0) {
		vec2 e = p / radio;
		float z = sqrt(max(1.0 - dot(e, e), 0.0));
		vec2 m = vec2(asin(clamp(e.x / max(sqrt(1.0 - e.y * e.y), 0.001), -1.0, 1.0)) / 6.2832 + tiempo * 0.006, asin(e.y) / 3.1416);
		vec2 s = vec2(semilla * 0.137, semilla * 0.071);
		float n1 = texture(ruido, m * vec2(0.9, 0.55) + s).r;
		float n2 = texture(ruido, m * vec2(2.3, 1.4) + s * 1.7).r;
		float h = n1 * 0.68 + n2 * 0.32;
		vec3 k;
		if (tipo == 6) {
			float f = sin(m.y * 26.0 + (n1 - 0.5) * 5.0 + semilla);
			k = mix(b, a, escalon(f * 0.5 + 0.5, 3.0, t));
			if (f > 0.72) k = c;
			float ojo = length((vec2(fract(m.x * 1.0 + semilla * 0.13) - 0.5, m.y - 0.11)) * vec2(5.0, 9.0));
			if (ojo < 0.6) k = mix(c, a, step(0.35, ojo));
		} else {
			k = mix(b, a, escalon((h - 0.30) * 2.4, 4.0, t));
			if (h > 0.60) k = mix(k, c, escalon((h - 0.58) * 5.0, 3.0, t));
			if (tipo == 7) {
				float cr = texture(ruido, m * vec2(4.1, 2.4) + s).r;
				if (cr > 0.66) k *= 0.62;
			}
			if (tipo == 5 && abs(n1 - 0.5) < 0.022) k = c;
			float mar = mix(0.22, 0.66, agua);
			if (h < mar && agua > 0.22) k = mix(vec3(0.08, 0.24, 0.46), vec3(0.20, 0.50, 0.68), escalon((h - mar + 0.16) * 5.0, 3.0, t));
			else if (verde > 0.0 && n2 > 0.72 - verde * 0.42) k = mix(vec3(0.14, 0.40, 0.28), vec3(0.42, 0.74, 0.40), escalon(n2, 3.0, t));
			if (abs(m.y) + (n2 - 0.5) * 0.12 > 0.5 - hielo * 0.34) k = mix(vec3(0.70, 0.84, 0.95), vec3(0.96, 1.0, 1.0), escalon(h, 3.0, t));
		}
		float l = dot(vec3(e, z), normalize(vec3(sol, 0.42)));
		float s2 = escalon(clamp(l * 1.25 + 0.34, 0.0, 1.0), 4.0, t);
		vec3 noche = k * 0.16 + vec3(0.012, 0.018, 0.05);
		vec3 dia = k * mix(0.42, 1.12, s2);
		k = mix(noche, dia, s2 * (0.30 + 0.70 * luz));
		if (tipo == 5 && abs(n1 - 0.5) < 0.022) k = max(k, c * 0.85);
		// Luces de las ciudades, de noche
		if (ciudades > 0.0 && s2 < 0.30) {
			float u = texture(ruido, floor(m * 70.0) / 70.0 * 3.7 + s).r;
			if (u > 0.69 - ciudades * 0.10 && t > 0.35) k = vec3(1.0, 0.86, 0.48);
		}
		// Orilla de aire
		if (d > 1.0 - 1.6 / radio && aire > 0.15) k = mix(k, mix(vec3(0.35, 0.62, 0.95), vec3(0.75, 0.95, 1.0), s2), 0.25 + 0.5 * aire * s2);
		sale = vec4(k, 1.0);
		if (banda > 0.5 && delante) sale = vec4(mix(b, c, escalon(an - 1.2, 3.0, t)) * (0.45 + 0.55 * luz), 1.0);
	}
	COLOR = sale;
}
