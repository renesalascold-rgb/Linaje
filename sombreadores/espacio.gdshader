shader_type canvas_item;
// El cielo de un sistema en pixeles exactos: estrellas lejanas, nebulosa y la estrella del centro con su luz.

uniform sampler2D ruido : filter_nearest, repeat_enable;
uniform vec2 tam = vec2(320.0, 180.0);
uniform vec2 cam;                    // Esquina de la pantalla en el mundo; la estrella está en (0, 0)
uniform float tiempo;
uniform float semilla;
uniform vec3 color : source_color = vec3(1.0, 0.88, 0.54);
uniform float luz = 1.0;             // 0: apagada
uniform float penumbra = 0.0;        // Cuánto se oscurece por las polillas
uniform float salto = 0.0;           // 0 a 1 mientras se viaja entre estrellas
uniform vec2 rumbo = vec2(1.0, 0.0);
uniform float solo_cielo = 0.0;      // 1: sin estrella al centro (fondo del mapa)
uniform vec3 nube_a : source_color = vec3(0.16, 0.12, 0.34);
uniform vec3 nube_b : source_color = vec3(0.07, 0.22, 0.36);

float bayer(vec2 p) {
	ivec2 i = ivec2(mod(p, 4.0));
	int m[16] = int[](0, 8, 2, 10, 12, 4, 14, 6, 3, 11, 1, 9, 15, 7, 13, 5);
	return (float(m[i.y * 4 + i.x]) + 0.5) / 16.0;
}

float escalon(float v, float n, float b) {
	return clamp(floor(v * n + b) / n, 0.0, 1.0);
}

float azar(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7)) + semilla) * 43758.5453);
}

// Una capa de estrellitas: cada celda puede tener una.
vec3 capa(vec2 p, float celda, float cuantas, float grande) {
	vec2 c = floor(p / celda);
	float a = azar(c);
	if (a > cuantas) return vec3(0.0);
	vec2 o = floor(vec2(azar(c + 7.3), azar(c + 19.1)) * (celda - 3.0)) + 1.0;
	vec2 d = abs(p - c * celda - o);
	float t = 0.55 + 0.45 * sin(tiempo * (0.6 + a * 9.0) + a * 60.0);
	vec3 col = mix(vec3(0.62, 0.74, 1.0), vec3(1.0, 0.90, 0.74), azar(c + 3.7));
	if (d.x + d.y < 0.5) return col * (0.45 + 0.55 * t);
	if (grande > 0.5 && a < cuantas * 0.16 && d.x + d.y < 1.5) return col * 0.5 * t;
	return vec3(0.0);
}

void fragment() {
	vec2 q = floor(UV * tam);
	float b = bayer(q);
	vec2 f1 = floor(cam * 0.08) + q;
	vec2 f2 = floor(cam * 0.22) + q;
	vec2 f3 = floor(cam * 0.45) + q;
	// Nebulosa
	vec2 n0 = (floor(cam * 0.05) + q + semilla * 37.0);
	float r1 = texture(ruido, n0 / 256.0).r;
	float r2 = texture(ruido, n0 / 97.0 + 0.31).r;
	float v = clamp((r1 - 0.46) * 2.6 + (r2 - 0.5) * 0.7, 0.0, 1.0);
	vec3 c = vec3(0.020, 0.028, 0.072);
	c = mix(c, nube_a * 0.62, escalon(v, 4.0, b));
	float w = clamp((texture(ruido, n0.yx / 211.0 + 0.6).r - 0.52) * 3.0, 0.0, 1.0);
	c = mix(c, nube_b * 0.62, escalon(w * (1.0 - v * 0.6), 4.0, b));
	if (salto > 0.0) {
		// Al saltar, las estrellas se estiran hacia atrás
		vec2 u = normalize(rumbo);
		vec2 s = vec2(dot(q, u), dot(q, vec2(-u.y, u.x)));
		float fila = floor(s.y / 3.0);
		float a = azar(vec2(fila, 3.0));
		float x = fract(s.x / 240.0 + tiempo * (1.2 + a * 2.2) + a);
		float l = salto * (0.10 + 0.35 * a);
		if (a > 0.45 && x < l) c += mix(vec3(0.35, 0.55, 0.95), vec3(0.85, 0.97, 1.0), x / l) * salto * (0.4 + 0.6 * a);
	} else {
		c += capa(f1, 13.0, 0.30, 0.0) * 0.55;
		c += capa(f2 + 100.0, 29.0, 0.36, 1.0) * 0.8;
		c += capa(f3 + 300.0, 61.0, 0.40, 1.0);
	}
	if (solo_cielo < 0.5 && salto < 0.5) {
		vec2 p = q + cam;
		float d = length(p);
		float an = atan(p.y, p.x);
		float vivo = clamp(luz, 0.0, 1.0);
		// Luz que llega al polvo
		float g = clamp(1.0 - d / (130.0 + 170.0 * vivo), 0.0, 1.0);
		c = mix(c, color * 0.40, escalon(g * g * (0.25 + 0.6 * vivo) * (0.8 + r2 * 0.4), 7.0, b) * step(0.01, vivo));
		// Corona
		float hierve = texture(ruido, vec2(an * 0.32 + tiempo * 0.015, d / 90.0 - tiempo * 0.05)).r;
		float co = clamp(1.0 - (d - 24.0) / (18.0 + 26.0 * hierve * vivo), 0.0, 1.0) * vivo;
		c = mix(c, mix(color * 0.85, color, 0.5), escalon(co * 0.85, 5.0, b));
		if (d < 24.5) {
			vec2 e = p / 24.5;
			float z = sqrt(max(1.0 - dot(e, e), 0.0));
			float m = texture(ruido, e / (z + 0.9) * 0.22 + vec2(tiempo * 0.010, tiempo * 0.006)).r;
			float k = escalon(clamp(z * 0.75 + (m - 0.5) * 1.5 + 0.15, 0.0, 1.0), 4.0, b);
			vec3 frio = mix(vec3(0.05, 0.04, 0.09), vec3(0.19, 0.12, 0.17), k);
			if (m > 0.60) frio = mix(frio, vec3(0.55, 0.18, 0.13), 0.6);
			vec3 calido = mix(color * 0.72, mix(color, vec3(1.0), 0.72), k);
			c = mix(frio, calido, escalon(vivo * 1.25, 8.0, b));
		}
	}
	// La penumbra se come las orillas
	if (penumbra > 0.0) {
		vec2 o = (q / tam - 0.5) * 2.0;
		float s = clamp(dot(o, o) * 0.62 + (r2 - 0.5) * 0.7 - 0.25, 0.0, 1.0) * penumbra;
		c = mix(c, vec3(0.030, 0.012, 0.055), escalon(s, 5.0, b) * 0.85);
	}
	COLOR = vec4(c, 1.0);
}
