// Faixa da rede de vôlei: malha de quadrados de 10 cm vazada (alpha), fita branca em cima e embaixo
// e as faixas laterais brancas sobre as linhas laterais. UV vem em metros (x = ao longo da rede, y = altura na faixa).
// Quando os quadrados ficam menores que ~2 pixels, a malha vira um cinza translúcido (evita "chuvisco").
shader_type spatial;
render_mode blend_mix, cull_disabled, diffuse_lambert, specular_disabled;

uniform vec3 cor_malha : source_color;
uniform vec3 cor_fita : source_color;
uniform float comprimento = 9.5;
uniform float altura_faixa = 1.0;
uniform float meia_largura_quadra = 4.5;
uniform float fita_superior = 0.07;
uniform float fita_inferior = 0.05;
uniform float largura_faixa_lateral = 0.05;
uniform float tamanho_quadrado = 0.10;
uniform float espessura_fio = 0.006;
uniform float opacidade_longe = 0.35;
// Balanço ao toque: ponto do impacto (m), segundos desde o toque (-1 = parada), sentido (+1/-1 em z).
uniform vec2 impacto_pos = vec2(0.0, 1.0);
uniform float impacto_t = -1.0;
uniform float impacto_dir = 1.0;
uniform float balanco_amp = 0.14;
uniform float balanco_dur = 1.1;
uniform float balanco_freq = 9.0;
uniform float balanco_alcance = 2.4;

void vertex() {
	if (impacto_t >= 0.0) {
		vec2 d = VERTEX.xy - impacto_pos;
		float dist = length(d);
		float alcance = exp(-dist * dist / (balanco_alcance * balanco_alcance));
		// As pontas da rede estão presas nos postes.
		float preso = 1.0 - smoothstep(comprimento * 0.5 - 0.8, comprimento * 0.5, abs(VERTEX.x));
		float onda = sin(impacto_t * balanco_freq * 6.2831 - dist * 2.2) * exp(-impacto_t * 4.5 / balanco_dur);
		VERTEX.z += impacto_dir * balanco_amp * alcance * preso * onda;
	}
}

float linha_aa(float d, float meia, float px) {
	float m = max(meia, px * 0.5);
	return clamp((m - d) / px + 0.5, 0.0, 1.0) * (meia / m);
}

float faixa(float t, float a, float b) {
	float px = max(fwidth(t), 1e-5);
	return clamp(min(t - a, b - t) / px + 0.5, 0.0, 1.0);
}

void fragment() {
	vec2 uv = UV;
	vec2 c = uv / tamanho_quadrado;
	vec2 fw = max(fwidth(c), vec2(1e-5));
	vec2 d = abs(fract(c) - 0.5);
	d = 0.5 - d; // distância até o fio mais próximo, em "quadrados"
	float meia = espessura_fio / tamanho_quadrado * 0.5;
	float fio = max(linha_aa(d.x, meia, fw.x), linha_aa(d.y, meia, fw.y));
	// Fio fino demais some: garante um mínimo visível de perto.
	fio = clamp(fio * 2.5, 0.0, 1.0);
	// Começa a virar "véu" cedo (resolução interna baixa) e sempre tem um fundo levemente escuro,
	// para a faixa da rede ser lida de longe, mas continuar vazada.
	float longe = smoothstep(0.12, 0.4, max(fw.x, fw.y));
	float a = max(mix(fio, opacidade_longe, longe), opacidade_longe * 0.3);

	float meio = comprimento * 0.5;
	float fita = max(faixa(uv.y, altura_faixa - fita_superior, altura_faixa + 1.0),
		faixa(uv.y, -1.0, fita_inferior));
	float lado = max(
		faixa(uv.x, meio - meia_largura_quadra - largura_faixa_lateral, meio - meia_largura_quadra),
		faixa(uv.x, meio + meia_largura_quadra, meio + meia_largura_quadra + largura_faixa_lateral));
	float branco = max(fita, lado);
	ALBEDO = mix(cor_malha, cor_fita, branco);
	ALPHA = max(a, branco);
	ROUGHNESS = 1.0;
}
