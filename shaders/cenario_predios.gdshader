// Prédios ao longe: paredes com grade de janelas (a maioria apagada, algumas acesas quentes/frias).
// UV em metros (x ao longo da fachada, y = altura). COLOR.rgb = cor da parede, COLOR.a = semente do prédio.
shader_type spatial;
render_mode diffuse_lambert, specular_disabled;

uniform vec3 cor_janela_apagada : source_color;
uniform vec3 cor_janela_quente : source_color;
uniform vec3 cor_janela_fria : source_color;
uniform float fracao_acesas = 0.18;
uniform float fracao_quentes = 0.6;
uniform float energia_janela = 1.4;
uniform vec2 tamanho_andar = vec2(3.2, 3.0);

varying float topo;
varying vec3 normal_mundo;

void vertex() {
	normal_mundo = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	topo = step(0.5, normal_mundo.y);
}

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(41.3, 289.1))) * 43758.5453);
}

void fragment() {
	vec3 parede = COLOR.rgb;
	float semente = COLOR.a * 97.0 + dot(normal_mundo, vec3(3.0, 0.0, 7.0));
	vec2 c = UV / tamanho_andar;
	vec2 cel = floor(c);
	vec2 f = fract(c);
	float px = max(fwidth(c.x), fwidth(c.y));
	float janela = step(0.22, f.x) * step(f.x, 0.78) * step(0.3, f.y) * step(f.y, 0.78);
	janela *= step(1.0, cel.y) * (1.0 - topo); // sem janela no térreo e no telhado
	float h = hash(cel + semente);
	float acesa = step(h, fracao_acesas);
	vec3 luz = mix(cor_janela_fria, cor_janela_quente, step(hash(cel * 1.7 + semente), fracao_quentes));
	// Muito longe (janela menor que 1 px): mistura média para não cintilar.
	float longe = smoothstep(0.35, 0.9, px);
	janela = mix(janela, 0.33 * (1.0 - topo) * step(1.0, cel.y), longe);
	vec3 alb = mix(parede, cor_janela_apagada, janela * (1.0 - acesa));
	alb = mix(alb, parede * 0.8, topo);
	ALBEDO = alb;
	EMISSION = luz * energia_janela * janela * acesa;
	ROUGHNESS = 0.9;
}
