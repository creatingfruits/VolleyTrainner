// Chão de concreto da quadra: variação suave (ruído), concreto mais escuro fora da zona livre,
// juntas de dilatação e as linhas pintadas (desenhadas aqui = nítidas, sem z-fighting).
// As medidas chegam do ConstrutorCenario (ConfigQuadra + ConfigCenario).
shader_type spatial;
render_mode diffuse_lambert, specular_disabled;

uniform vec3 cor_concreto : source_color;
uniform vec3 cor_concreto_fora : source_color;
uniform vec3 cor_quadra : source_color;
uniform vec3 cor_rua : source_color;
// Limites do alambrado (fora dele é rua/asfalto).
uniform vec2 meia_alambrado = vec2(9.5, 15.0);
uniform vec3 cor_linha : source_color;
uniform float variacao = 0.12;
// x = meia largura, y = meio comprimento da quadra.
uniform vec2 meia_quadra = vec2(4.5, 9.0);
// Limites da zona livre (meia largura, meio comprimento).
uniform vec2 meia_zona = vec2(7.5, 13.0);
uniform float espessura_linha = 0.05;
uniform float linha_ataque = 3.0;
uniform float espaco_juntas = 3.0;
uniform float linha_min_pixels = 1.2;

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

// Cobertura (0..1) de uma faixa [centro ± meia] na coordenada t, com largura mínima em pixels.
float faixa(float t, float centro, float meia) {
	float px = max(fwidth(t), 1e-5);
	float meia_ef = max(meia, px * linha_min_pixels * 0.5);
	float c = clamp((meia_ef - abs(t - centro)) / px + 0.5, 0.0, 1.0);
	// Linha "engordada" de longe fica um pouco mais fraca, mas ainda legível.
	return c * mix(1.0, meia / meia_ef, 0.35);
}

float dentro(float t, float limite) {
	float px = max(fwidth(t), 1e-5);
	return clamp((limite - abs(t)) / px + 0.5, 0.0, 1.0);
}

void fragment() {
	vec2 p = pos_mundo.xz;
	float n = ruido(p * 0.35) * 0.6 + ruido(p * 1.7) * 0.3 + ruido(p * 7.0) * 0.1;
	float dentro_zona = dentro(p.x, meia_zona.x) * dentro(p.y, meia_zona.y);
	float dentro_alambrado = dentro(p.x, meia_alambrado.x) * dentro(p.y, meia_alambrado.y);
	vec3 cor = mix(cor_rua, cor_concreto_fora, dentro_alambrado);
	cor = mix(cor, cor_concreto, dentro_zona);
	float dentro_quadra = dentro(p.x, meia_quadra.x) * dentro(p.y, meia_quadra.y);
	cor = mix(cor, cor_quadra, dentro_quadra);
	cor *= 1.0 + (n - 0.5) * 2.0 * variacao;

	// Juntas de dilatação (só fora da quadra pintada).
	vec2 g = abs(fract(p / espaco_juntas + 0.5) - 0.5) * espaco_juntas;
	float junta = max(faixa(g.x, 0.0, 0.01), faixa(g.y, 0.0, 0.01));
	cor *= 1.0 - junta * 0.18 * (1.0 - dentro_quadra) * dentro_alambrado;

	// Linhas: ficam DENTRO da quadra (fazem parte dela), como na regra.
	float e = espessura_linha * 0.5;
	float lim_x = dentro(p.x, meia_quadra.x + 0.001);
	float lim_z = dentro(p.y, meia_quadra.y + 0.001);
	float linhas = 0.0;
	linhas = max(linhas, faixa(abs(p.x), meia_quadra.x - e, e) * lim_z);       // laterais
	linhas = max(linhas, faixa(abs(p.y), meia_quadra.y - e, e) * lim_x);       // fundo
	linhas = max(linhas, faixa(p.y, 0.0, e) * lim_x);                           // central (sob a rede)
	linhas = max(linhas, faixa(abs(p.y), linha_ataque - e, e) * lim_x);        // ataque (borda de trás a 3 m)
	cor = mix(cor, cor_linha, linhas);

	ALBEDO = cor;
	ROUGHNESS = 0.95;
}
