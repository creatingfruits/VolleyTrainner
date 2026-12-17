// Toon dos atletas: 3 faixas de luz (sombra / meio-tom / luz) com borda suave,
// aro de luz fraco e detalhes desenhados no shader (rosto e número da camisa).
// Cores vêm da cor por vértice. UV = coordenada da "tela" de desenho da parte,
// UV2.x = região (0 nada, 1 rosto, 2 número), UV2.y = profundidade na tela (frente < 0).
shader_type spatial;
render_mode cull_back, specular_disabled;

uniform int numero = 7;
uniform vec4 cor_numero : source_color = vec4(0.85, 0.7, 0.35, 1.0);
uniform vec4 cor_tracos : source_color = vec4(0.09, 0.09, 0.14, 1.0);
uniform vec4 cor_bochecha : source_color = vec4(0.95, 0.5, 0.5, 1.0);
// Altura dos olhos na tela do rosto (unidades do raio da cabeça).
uniform float y_olhos = 0.24;
// Expressão (mudam em tempo de execução): abertura do olho, deslocamento da pupila (-1..1),
// inclinação e altura das sobrancelhas (+ = bravo/concentrado), curva da boca (+ sorriso),
// abertura e largura da boca, olho feliz (arco ^).
uniform float olho_abre = 1.0;
uniform vec2 olhar = vec2(0.0);
uniform float sobr_incl = 0.1;
uniform float sobr_alt = 0.0;
uniform float boca_curva = 0.35;
uniform float boca_aberta = 0.0;
uniform float boca_larg = 1.0;
uniform float olho_feliz = 0.0;
// Número: centro (y) e altura do dígito na frente e nas costas (unidades da tela do tronco).
uniform vec2 numero_frente = vec2(0.30, 0.62);
uniform vec2 numero_costas = vec2(0.10, 1.05);
// Faixas de luz.
uniform float nivel_sombra = 0.3;
uniform float nivel_meio = 0.58;
uniform float nivel_luz = 0.85;
uniform float limiar_meio = 0.06;
uniform float limiar_luz = 0.42;
uniform float suavidade = 0.05;
uniform vec4 cor_aro : source_color = vec4(0.75, 0.8, 1.0, 1.0);
uniform float forca_aro = 0.18;

varying vec3 v_tela;
varying float v_regiao;

void vertex() {
	v_tela = vec3(UV, UV2.y);
	v_regiao = UV2.x;
}

float caixa(vec2 p, vec2 c, vec2 meia) {
	vec2 d = abs(p - c) - meia;
	return step(max(d.x, d.y), 0.0);
}

// Dígito de 7 segmentos em p (caixa de -0,5..0,5 × -1..1).
float digito(vec2 p, int n) {
	int m = 0x3F;
	if (n == 1) m = 0x06; else if (n == 2) m = 0x5B; else if (n == 3) m = 0x4F;
	else if (n == 4) m = 0x66; else if (n == 5) m = 0x6D; else if (n == 6) m = 0x7D;
	else if (n == 7) m = 0x07; else if (n == 8) m = 0x7F; else if (n == 9) m = 0x6F;
	float t = 0.17;
	float r = 0.0;
	if ((m & 1) != 0) r += caixa(p, vec2(0.0, 0.88), vec2(0.5, t));
	if ((m & 2) != 0) r += caixa(p, vec2(0.38, 0.45), vec2(t, 0.55));
	if ((m & 4) != 0) r += caixa(p, vec2(0.38, -0.45), vec2(t, 0.55));
	if ((m & 8) != 0) r += caixa(p, vec2(0.0, -0.88), vec2(0.5, t));
	if ((m & 16) != 0) r += caixa(p, vec2(-0.38, -0.45), vec2(t, 0.55));
	if ((m & 32) != 0) r += caixa(p, vec2(-0.38, 0.45), vec2(t, 0.55));
	if ((m & 64) != 0) r += caixa(p, vec2(0.0, 0.0), vec2(0.5, t * 0.9));
	return clamp(r, 0.0, 1.0);
}

float numero_camisa(vec2 p, vec2 centro_alt) {
	float esc = centro_alt.y * 0.5;
	vec2 q = (p - vec2(0.0, centro_alt.x)) / esc;
	int n = clamp(numero, 0, 99);
	if (n < 10) {
		return digito(q, n);
	}
	float larg = 0.72;
	return max(digito(q + vec2(larg, 0.0), n / 10), digito(q - vec2(larg, 0.0), n % 10));
}

vec3 rosto(vec2 p, vec3 pele) {
	vec3 c = pele;
	// Bochechas rosadas suaves (mais fortes quando feliz).
	vec2 pb = vec2(abs(p.x) - 0.5, p.y - (y_olhos - 0.27));
	c = mix(c, cor_bochecha.rgb, (0.35 + 0.3 * olho_feliz) * step(length(pb / vec2(1.0, 0.7)), 0.12));
	// Olhos: contorno escuro, branco do olho e pupila que desliza para onde o atleta olha.
	float lado = p.x < 0.0 ? -1.0 : 1.0;
	vec2 po = vec2(p.x - lado * 0.33, p.y - y_olhos);
	float abre = max(olho_abre, 0.06);
	vec2 raio = vec2(0.125, 0.19 * abre);
	float contorno = step(length(po / (raio * 1.22)), 1.0);
	float branco = step(length(po / raio), 1.0);
	vec2 pp = po - vec2(olhar.x * 0.045, olhar.y * 0.05 * abre);
	float pupila = step(length(pp / vec2(0.085, max(0.15 * abre, 0.03))), 1.0);
	// Olho feliz: arco ^ (só a metade de cima de um anel).
	float arco = step(abs(length(po / vec2(0.125, 0.12)) - 1.0), 0.28) * step(-0.02, po.y);
	vec3 col = c;
	col = mix(col, cor_tracos.rgb, mix(contorno, arco, step(0.5, olho_feliz)));
	col = mix(col, vec3(0.97), branco * (1.0 - step(0.5, olho_feliz)) * step(0.28, abre));
	col = mix(col, cor_tracos.rgb, pupila * (1.0 - step(0.5, olho_feliz)));
	// Sobrancelhas grossas: + sobr_incl = ponta de dentro mais baixa (bravo), - = triste.
	float t = abs(p.x) - 0.35;
	vec2 ps = vec2(t, p.y - (y_olhos + 0.27 + sobr_alt * 0.1) - t * (0.05 + 0.8 * sobr_incl) + 0.0);
	float sobr = caixa(ps, vec2(0.0), vec2(0.14, 0.05));
	// Boca: linha curva (sorriso/careta) + elipse escura quando aberta.
	vec2 pm = p - vec2(0.0, y_olhos - 0.12);
	float w = 0.16 * boca_larg;
	float xn = clamp(pm.x / w, -1.0, 1.0);
	float yc = -boca_curva * 0.05 + boca_curva * 0.10 * xn * xn;
	float linha = step(abs(pm.y - yc), 0.04) * step(abs(pm.x), w);
	vec2 rb = vec2(max(w * 0.9, 0.05), 0.02 + 0.09 * boca_aberta);
	float aberta = step(length((pm - vec2(0.0, yc * 0.5 - 0.02 * boca_aberta)) / rb), 1.0) * step(0.05, boca_aberta);
	col = mix(col, cor_tracos.rgb, clamp(sobr + linha * (1.0 - aberta) + aberta, 0.0, 1.0));
	return col;
}

void fragment() {
	vec3 cor = COLOR.rgb;
	int reg = int(v_regiao + 0.5);
	if (reg == 1 && v_tela.z < 0.0) {
		cor = rosto(v_tela.xy, cor);
	} else if (reg == 2) {
		bool frente = v_tela.z < 0.0;
		vec2 p = frente ? vec2(-v_tela.x, v_tela.y) : v_tela.xy;
		float m = numero_camisa(p, frente ? numero_frente : numero_costas);
		cor = mix(cor, cor_numero.rgb, m);
	}
	ALBEDO = cor;
	float aro = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	EMISSION = cor_aro.rgb * cor * aro * forca_aro;
}

void light() {
	float nl = dot(NORMAL, LIGHT) * ATTENUATION;
	float faixa = mix(nivel_sombra, nivel_meio, smoothstep(limiar_meio - suavidade, limiar_meio + suavidade, nl));
	faixa = mix(faixa, nivel_luz, smoothstep(limiar_luz - suavidade, limiar_luz + suavidade, nl));
	DIFFUSE_LIGHT += faixa * LIGHT_COLOR / PI;
}
