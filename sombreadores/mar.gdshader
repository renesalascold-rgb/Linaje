shader_type canvas_item;
// Pinta agua, siluetas lejanas y roca en pixeles exactos, con tramado en lugar de degradados.

uniform sampler2D mapa : filter_linear, repeat_disable;
uniform sampler2D ruido : filter_nearest, repeat_enable;
uniform vec2 tam = vec2(320.0, 180.0);
uniform vec2 cam;
uniform vec2 mundo = vec2(3200.0, 4480.0);
uniform vec2 jugador;
uniform float vision = 80.0;
uniform float tiempo;
uniform float alto_zona = 1120.0;
uniform vec3 agua_a[4];
uniform vec3 agua_b[4];
uniform vec3 roca[4];
uniform vec3 borde[4];
uniform vec3 brillo[4];
uniform float luz[4];
uniform vec4 destello = vec4(0.0);   // x, y, radio, fuerza

float bayer(vec2 p) {
	ivec2 i = ivec2(mod(p, 4.0));
	int m[16] = int[](0, 8, 2, 10, 12, 4, 14, 6, 3, 11, 1, 9, 15, 7, 13, 5);
	return (float(m[i.y * 4 + i.x]) + 0.5) / 16.0;
}

float escalon(float v, float n, float b) {
	return clamp(floor(v * n + b) / n, 0.0, 1.0);
}

void fragment() {
	vec2 s = floor(UV * tam);
	vec2 p = s + cam;
	float b = bayer(p);

	// Zona, con una frontera ondulada y tramada
	float f = p.y / alto_zona + (texture(ruido, vec2(p.x / 700.0, 0.3)).r - 0.5) * 0.10;
	float zf = clamp(f - 0.5, 0.0, 3.0);
	int z0 = int(floor(zf));
	float mezcla = clamp((fract(zf) - 0.5) * 9.0 + 0.5, 0.0, 1.0);
	int z = (mezcla > b) ? min(z0 + 1, 3) : z0;

	float ambiente = luz[z];
	float dj = distance(p, jugador);
	float cerca = clamp(1.0 - dj / vision, 0.0, 1.0);
	float fl = destello.w * clamp(1.0 - abs(distance(p, destello.xy) - destello.z) / 26.0, 0.0, 1.0);

	// Agua
	float prof = fract(clamp(p.y / alto_zona, 0.0, 3.999));
	vec3 c = mix(agua_a[z], agua_b[z], escalon(prof, 7.0, b));
	// Siluetas lejanas en dos planos
	vec2 q1 = floor(s + cam * 0.35);
	vec2 q2 = floor(s + cam * 0.6);
	float n1 = texture(ruido, q1 / vec2(620.0, 760.0)).r + 0.25 * texture(ruido, q1 / 150.0).r;
	float n2 = texture(ruido, q2 / vec2(480.0, 600.0) + 0.37).r + 0.2 * texture(ruido, q2 / 110.0).r;
	if (n1 > 0.70) c = mix(c, agua_b[z], 0.45);
	if (n2 > 0.72) c = mix(c, roca[z], 0.50);
	// Rayos de luna
	float rayo = sin((p.x + p.y * 0.55) * 0.021 + tiempo * 0.12) + 0.6 * sin((p.x + p.y * 0.5) * 0.047 - tiempo * 0.17);
	float baja = clamp(1.0 - p.y / 1050.0, 0.0, 1.0);
	c += vec3(0.16, 0.30, 0.30) * escalon(clamp((rayo - 0.55) * 0.8, 0.0, 1.0) * baja, 4.0, b) * 0.55;
	// Superficie
	float ola = 12.0 + sin(p.x * 0.05 + tiempo) * 2.0 + sin(p.x * 0.021 - tiempo * 0.7) * 2.0;
	if (p.y < ola + 2.0) c = vec3(0.80, 0.97, 0.95);
	if (p.y < ola) c = vec3(0.035, 0.05, 0.12);
	// Luz propia en el agua
	c += brillo[z] * escalon(cerca * cerca * 0.5, 8.0, b) * 0.22;
	c *= mix(0.62, 1.0, max(ambiente, escalon(cerca * 1.4, 5.0, b)));
	// Polvo que cae
	vec2 w = floor(p + vec2(sin(tiempo * 0.3) * 6.0, -tiempo * 5.0));
	vec2 cel = floor(w / 23.0);
	float h = fract(sin(dot(cel, vec2(127.1, 311.7))) * 43758.5453);
	if (h > 0.55 && all(equal(floor(mod(w, 23.0)), floor(vec2(h * 91.0, h * 173.0) - 23.0 * floor(vec2(h * 91.0, h * 173.0) / 23.0)))))
		c = mix(c, brillo[z], 0.35 + 0.4 * cerca);

	// Roca
	float det = (texture(ruido, p / 96.0).r - 0.5) * 0.075 + (texture(ruido, p / 37.0).r - 0.5) * 0.04;
	float d = texture(mapa, p / mundo).r + det;
	if (d > 0.5) {
		float arriba = texture(mapa, (p - vec2(0.0, 5.0)) / mundo).r + det;
		float lum = clamp(ambiente * 0.55 + cerca * 1.25 + fl, 0.0, 1.0);
		float hondo = clamp((d - 0.5) * 9.0, 0.0, 1.0);
		float veta = texture(ruido, p / vec2(210.0, 90.0)).r;
		vec3 r = mix(borde[z] * 0.62, roca[z], escalon(hondo * 1.15 + (veta - 0.5) * 0.5, 4.0, b));
		r *= mix(0.45, 1.25, escalon(lum, 5.0, b));
		float orilla = d - 0.5;
		if (orilla < 0.022) r = roca[z] * 0.5;
		else if (orilla < 0.06) r = borde[z] * mix(0.45, 1.1, escalon(lum, 4.0, b));
		if (arriba < 0.5 && orilla > 0.012) r = mix(borde[z], brillo[z], 0.35) * mix(0.5, 1.15, escalon(lum, 4.0, b));
		// Cristales
		vec2 k = floor(p / 3.0);
		float hk = fract(sin(dot(k, vec2(12.9898, 78.233))) * 43758.5453);
		if (hk > 0.994 && hondo < 0.95) r = brillo[z] * (0.35 + 0.65 * lum) * (0.7 + 0.3 * sin(tiempo * 2.0 + hk * 900.0));
		c = r;
	} else {
		c += brillo[z] * fl * 0.5;
	}
	COLOR = vec4(c, 1.0);
}
