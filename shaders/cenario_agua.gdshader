// Água do rio/canal: reflete a cor do céu (mesmo degradê do céu) com fresnel e ondinhas animadas.
// Sem sondas de reflexo (barato). As cores do céu chegam do ConstrutorCenario.
shader_type spatial;
render_mode diffuse_lambert, specular_schlick_ggx;

uniform vec3 cor_funda : source_color;
uniform vec3 cor_zenite : source_color;
uniform vec3 cor_meio : source_color;
uniform vec3 cor_horizonte : source_color;
uniform float altura_faixa_quente = 0.10;
uniform float altura_meio = 0.45;
uniform float velocidade = 0.35;
uniform float escala = 0.6;
uniform float forca = 0.08;

varying vec3 pos_mundo;

void vertex() {
	pos_mundo = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float ruido(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}

float ondas(vec2 p) {
	float t = TIME * velocidade;
	return ruido(p * escala + vec2(t, t * 0.6)) * 0.6 + ruido(p * escala * 2.3 - vec2(t * 0.8, -t)) * 0.4;
}

vec3 ceu(float y) {
	float a = smoothstep(0.0, altura_faixa_quente, y);
	float b = smoothstep(altura_faixa_quente, altura_meio, y);
	return mix(mix(cor_horizonte, cor_meio, a), cor_zenite, b);
}

void fragment() {
	vec2 p = pos_mundo.xz;
	// Ondas mais esticadas no sentido da correnteza (X) = reflexos em faixas, como na foto de referência.
	vec2 q = p * vec2(0.35, 1.0);
	float e = 0.15;
	float h0 = ondas(q);
	vec2 grad = vec2(ondas(q + vec2(e, 0.0)) - h0, ondas(q + vec2(0.0, e)) - h0) / e;
	vec3 n_mundo = normalize(vec3(-grad.x * forca, 1.0, -grad.y * forca));
	vec3 n_view = normalize((VIEW_MATRIX * vec4(n_mundo, 0.0)).xyz);
	NORMAL = n_view;
	vec3 v_mundo = normalize((INV_VIEW_MATRIX * vec4(VIEW, 0.0)).xyz);
	vec3 r = reflect(-v_mundo, n_mundo);
	float fres = pow(1.0 - clamp(dot(n_mundo, v_mundo), 0.0, 1.0), 4.0);
	fres = mix(0.25, 1.0, fres);
	vec3 refl = ceu(max(r.y, 0.0));
	ALBEDO = cor_funda * 0.4;
	EMISSION = mix(cor_funda, refl, fres) * 0.85;
	ROUGHNESS = 0.15;
	SPECULAR = 0.5;
}
