shader_type canvas_item;
// Suelo visto desde arriba en pixeles exactos: pasto, bosque, orilla, agua, peñascos, luz de los fuegos y lo no descubierto.

uniform sampler2D mapa : filter_linear, repeat_disable;
uniform sampler2D vistas : filter_linear, repeat_disable;
uniform sampler2D ruido : filter_nearest, repeat_enable;
uniform vec2 tam = vec2(320.0, 180.0);
uniform vec2 cam;
uniform vec2 mundo = vec2(1792.0, 1344.0);
uniform float tiempo;
uniform float noche;
uniform float frio = 0.0;            // 1: todo nevado
uniform vec4 luces[24];              // x, y, radio, fuerza
uniform vec4 territorio;             // x, y, radio, visible

float bayer(vec2 p) {
	ivec2 i = ivec2(mod(p, 4.0));
	int m[16] = int[](0, 8, 2, 10, 12, 4, 14, 6, 3, 11, 1, 9, 15, 7, 13, 5);
	return (float(m[i.y * 4 + i.x]) + 0.5) / 16.0;
}

float escalon(float v, float n, float b) {
	return clamp(floor(v * n + b) / n, 0.0, 1.0);
}

void fragment() {
	vec2 p = floor(UV * tam) + cam;
	float b = bayer(p);
	float r1 = texture(ruido, p / 256.0).r;
	float r2 = texture(ruido, p / 83.0 + 0.4).r;
	vec3 m = texture(mapa, p / mundo).rgb;
	m += vec3((r1 - 0.5) * 0.10 + (r2 - 0.5) * 0.05, (r1 - 0.5) * 0.25, (r2 - 0.5) * 0.12 + (r1 - 0.5) * 0.06);
	vec3 arriba = texture(mapa, (p - vec2(0.0, 5.0)) / mundo).rgb;

	// Pasto y bosque
	vec3 pasto = mix(vec3(0.20, 0.42, 0.33), vec3(0.25, 0.50, 0.34), escalon(r1 * 1.4 - 0.2, 4.0, b));
	vec3 selva = mix(vec3(0.11, 0.29, 0.28), vec3(0.14, 0.35, 0.29), escalon(r2 * 1.4 - 0.2, 4.0, b));
	vec3 c = mix(pasto, selva, escalon(clamp((m.g - 0.46) * 5.0, 0.0, 1.0), 4.0, b));
	vec2 cel = floor(p / 9.0);
	float h = fract(sin(dot(cel, vec2(127.1, 311.7))) * 43758.5453);
	vec2 o = floor(vec2(h * 71.0, h * 193.0)) - 9.0 * floor(vec2(h * 71.0, h * 193.0) / 9.0);
	vec2 q = mod(p, 9.0) - o;
	if (h > 0.45 && q.x >= 0.0 && q.x < 1.0 && q.y >= 0.0 && q.y < 2.0) c = mix(c, vec3(0.42, 0.72, 0.45), 0.5);
	if (h > 0.93 && q.x >= 0.0 && q.x < 2.0 && q.y >= 0.0 && q.y < 2.0) c = (h > 0.965) ? vec3(1.0, 0.75, 0.88) : vec3(0.98, 0.90, 0.60);

	// Nieve de la temporada de frío
	if (frio > 0.0 && escalon(clamp(frio * 1.5 - r1 * 0.9 + (r2 - 0.5) * 0.5, 0.0, 1.0), 4.0, b) > 0.5) c = mix(vec3(0.72, 0.82, 0.92), vec3(0.86, 0.93, 0.98), escalon(r2 * 1.3 - 0.1, 3.0, b));

	// Arena y agua
	if (m.r > 0.425) c = mix(vec3(0.66, 0.60, 0.44), vec3(0.76, 0.70, 0.52), escalon(r2, 3.0, b));
	if (m.r > 0.475) {
		float ola = sin(p.y * 0.35 + r1 * 14.0 + tiempo * 1.3) + sin(p.x * 0.12 - tiempo * 0.8 + r2 * 9.0);
		float hondo = escalon(clamp((m.r - 0.475) * 6.0, 0.0, 1.0), 5.0, b);
		c = mix(vec3(0.20, 0.55, 0.62), vec3(0.09, 0.26, 0.42), hondo);
		if (ola > 1.62) c = mix(c, vec3(0.62, 0.90, 0.92), 0.5);
		if (m.r < 0.487 + 0.006 * sin(tiempo * 1.5 + p.x * 0.1)) c = vec3(0.82, 0.96, 0.94);
	}
	// Peñascos: cara de arriba clara y pared oscura hacia abajo
	if (m.b > 0.47 && m.r < 0.43) {
		c = mix(vec3(0.32, 0.36, 0.50), vec3(0.44, 0.50, 0.64), escalon(clamp((m.b - 0.47) * 6.0 + (r2 - 0.5), 0.0, 1.0), 4.0, b));
		if (m.b < 0.495) c = vec3(0.60, 0.68, 0.82);
	} else if (arriba.b + (r2 - 0.5) * 0.12 > 0.47 && m.r < 0.43) {
		c = mix(vec3(0.16, 0.18, 0.30), vec3(0.22, 0.25, 0.38), step(0.5, fract(p.x * 0.21 + r1 * 3.0)));
	}

	// Territorio
	if (territorio.w > 0.0) {
		float dt = distance(p, territorio.xy);
		if (dt > territorio.z) c *= 0.55;
		else if (dt > territorio.z - 1.6 && mod(atan(p.y - territorio.y, p.x - territorio.x) * 24.0 + tiempo * 2.0, 2.0) < 1.2) c = vec3(0.49, 0.95, 0.88);
	}

	// Luz de noche
	float lum = 0.0;
	for (int k = 0; k < 24; k++) {
		if (luces[k].w > 0.0) lum = max(lum, luces[k].w * clamp(1.35 - distance(p, luces[k].xy) / luces[k].z, 0.0, 1.0));
	}
	lum = escalon(lum, 5.0, b);
	vec3 oscuro = c * vec3(0.26, 0.32, 0.52);
	vec3 tibio = c * vec3(1.16, 0.98, 0.80);
	c = mix(c, mix(oscuro, tibio, lum), noche);

	// Sin descubrir
	float v = texture(vistas, p / mundo).r + (r1 - 0.5) * 0.25;
	float ve = escalon(clamp(v * 1.9 - 0.35, 0.0, 1.0), 4.0, b);
	c = mix(mix(vec3(0.035, 0.05, 0.11), vec3(0.06, 0.09, 0.17), step(0.62, r2)), c, ve);
	COLOR = vec4(c, 1.0);
}
