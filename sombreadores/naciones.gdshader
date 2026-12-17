shader_type canvas_item;
// El continente en pixeles exactos: mar con profundidad, cuatro terrenos, color y frontera de cada nación.

uniform sampler2D indice : filter_nearest, repeat_disable;
uniform sampler2D suave : filter_linear, repeat_disable;
uniform sampler2D ruido : filter_nearest, repeat_enable;
uniform vec2 tam = vec2(320.0, 180.0);
uniform vec2 cam;
uniform vec2 mundo = vec2(1008.0, 648.0);
uniform float esc = 1.0;             // Cuántos pixeles del mundo caben en uno de la pantalla
uniform float tiempo;
uniform vec4 color[36];              // Color del dueño de cada región; a = 0 si es libre
uniform vec4 estado[36];             // x: elegida, y: en guerra, z: se puede llegar, w: quemada
uniform float eligiendo = 0.0;       // 1 mientras se escoge a dónde van las tropas

float bayer(vec2 p) {
	ivec2 i = ivec2(mod(p, 4.0));
	int m[16] = int[](0, 8, 2, 10, 12, 4, 14, 6, 3, 11, 1, 9, 15, 7, 13, 5);
	return (float(m[i.y * 4 + i.x]) + 0.5) / 16.0;
}

float escalon(float v, float n, float b) {
	return clamp(floor(v * n + b) / n, 0.0, 1.0);
}

vec2 vaiven(vec2 p) {
	return vec2(texture(ruido, p / 190.0).r - 0.5, texture(ruido, p / 190.0 + 0.37).r - 0.5) * 15.0;
}

int region(vec2 p) {
	return int(texture(indice, (p + vaiven(p)) / mundo).r * 255.0 + 0.5);
}

void fragment() {
	vec2 q = floor(UV * tam);
	vec2 p = q * esc + cam;
	float b = bayer(q + floor(cam / esc));
	float r1 = texture(ruido, p / 256.0).r;
	float r2 = texture(ruido, p / 83.0 + 0.4).r;
	vec4 m = texture(suave, (p + vaiven(p) * 0.6) / mundo);
	float tierra = m.r + (r2 - 0.5) * 0.10;
	if (p.x < 0.0 || p.y < 0.0 || p.x >= mundo.x || p.y >= mundo.y) tierra = 0.0;
	vec3 c;
	if (tierra < 0.5) {
		float hondo = escalon(clamp((0.5 - tierra) * 1.7 + (r1 - 0.5) * 0.25, 0.0, 1.0), 5.0, b);
		c = mix(vec3(0.19, 0.50, 0.60), vec3(0.06, 0.17, 0.33), hondo);
		float ola = sin(p.y * 0.30 / esc + r1 * 14.0 + tiempo * 1.1) + sin(p.x * 0.11 / esc - tiempo * 0.7 + r2 * 9.0);
		if (ola > 1.70) c = mix(c, vec3(0.45, 0.78, 0.86), 0.45);
		if (tierra > 0.415 + 0.03 * sin(tiempo * 1.2 + p.x * 0.05)) c = vec3(0.74, 0.94, 0.93);
	} else {
		vec3 llano = mix(vec3(0.27, 0.52, 0.34), vec3(0.36, 0.61, 0.38), escalon(r1 * 1.5 - 0.25, 4.0, b));
		vec3 bosque = mix(vec3(0.13, 0.33, 0.29), vec3(0.18, 0.41, 0.32), escalon(r2 * 1.4 - 0.2, 4.0, b));
		vec3 monte = mix(vec3(0.36, 0.40, 0.45), vec3(0.46, 0.50, 0.52), escalon(r2 * 1.4 - 0.2, 4.0, b));
		vec3 seco = mix(vec3(0.74, 0.60, 0.38), vec3(0.84, 0.71, 0.47), escalon(r1 * 1.5 - 0.25, 4.0, b));
		c = mix(llano, bosque, escalon(clamp(m.g * 3.0 - 1.0 + (r2 - 0.5), 0.0, 1.0), 4.0, b));
		c = mix(c, monte, escalon(clamp(m.b * 3.0 - 1.0 + (r2 - 0.5), 0.0, 1.0), 4.0, b));
		c = mix(c, seco, escalon(clamp(m.a * 3.0 - 1.0 + (r1 - 0.5), 0.0, 1.0), 4.0, b));
		if (tierra < 0.56) c = mix(vec3(0.80, 0.72, 0.52), vec3(0.88, 0.80, 0.60), step(0.5, r2));

		int k = region(p);
		if (k < 36) {
			vec4 d = color[k];
			vec4 e = estado[k];
			if (e.w > 0.0 && r2 + b * 0.3 > 0.72) c *= 0.55;
			float brillo = dot(c, vec3(0.30, 0.55, 0.15));
			if (d.a > 0.0) c = mix(c, d.rgb * (0.42 + 0.80 * brillo), esc > 1.5 ? 0.66 : 0.15);
			else if (esc > 1.5) c = mix(c, vec3(brillo) * vec3(0.92, 0.95, 1.0), 0.45);
			// Frontera: línea firme entre naciones, punteada entre regiones de la misma
			bool cerca = false; bool orilla = false; bool ajena = false;
			for (int i = 0; i < 4; i++) {
				vec2 u = i == 0 ? vec2(1.0, 0.0) : (i == 1 ? vec2(-1.0, 0.0) : (i == 2 ? vec2(0.0, 1.0) : vec2(0.0, -1.0)));
				int v = region(p + u * esc);
				if (v != k && v < 36) { cerca = true; if (distance(color[v], d) > 0.01) ajena = true; }
				if (esc < 1.5) {
					int w = region(p + u * 3.0);
					if (w != k && w < 36 && distance(color[w], d) > 0.01) orilla = true;
				}
			}
			if (cerca && ajena) c = d.a > 0.0 ? d.rgb * 0.62 : c * 0.55;
			else if (cerca && mod(q.x + q.y + cam.x / esc + cam.y / esc, 4.0) < 2.0) c *= 0.66;
			else if (orilla && d.a > 0.0) c = mix(c, d.rgb, 0.62);
			if (e.y > 0.0 && mod(q.x + q.y + floor(tiempo * 9.0), 8.0) < 1.0) c = mix(c, vec3(1.0, 0.36, 0.32), 0.7);
			if (e.x > 0.0) c = mix(c, vec3(1.0, 0.97, 0.80), 0.16 + 0.10 * sin(tiempo * 5.0));
			if (eligiendo > 0.5) c = e.z > 0.0 ? mix(c, vec3(1.0, 0.96, 0.72), 0.14 + 0.10 * sin(tiempo * 5.0)) : c * 0.45;
		}
	}
	// Sombras de nubes que pasan despacio
	float nube = texture(ruido, (p + vec2(tiempo * 7.0, tiempo * 2.0)) / 620.0).r;
	if (nube + b * 0.12 > 0.74) c *= 0.84;
	COLOR = vec4(c, 1.0);
}
