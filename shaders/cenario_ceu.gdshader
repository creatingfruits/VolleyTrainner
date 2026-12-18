// Céu "hora azul": azul-acinzentado no alto -> lavanda -> faixa quente bem suave no horizonte,
// nuvens difusas de ruído barato e um pouco mais escuro abaixo do horizonte.
// Sem TIME de propósito: céu parado = o mapa de radiância não é refeito a cada quadro (economia no celular).
shader_type sky;

uniform vec3 cor_zenite : source_color;
uniform vec3 cor_meio : source_color;
uniform vec3 cor_horizonte : source_color;
uniform vec3 cor_abaixo : source_color;
uniform float altura_faixa_quente = 0.10;
uniform float altura_meio = 0.45;
uniform vec3 cor_nuvem : source_color;
uniform vec3 cor_nuvem_sombra : source_color;
uniform float cobertura = 0.48;
uniform float opacidade_nuvens = 0.55;
uniform float escala_nuvens = 1.6;
uniform float forca_brilho_sol = 0.35;
uniform float densidade_estrelas = 0.0;
uniform float escala_estrelas = 46.0;
uniform float brilho_estrelas = 0.9;
uniform vec3 cor_estrela : source_color = vec3(0.9, 0.93, 1.0);

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float hash3(vec3 p) {
	return fract(sin(dot(p, vec3(12.9898, 78.233, 45.164))) * 43758.5453);
}

// Estrelas: uma por célula da grade 3D sobre a direção do olhar (só nas células sorteadas).
float estrelas(vec3 d) {
	vec3 q = d * escala_estrelas;
	vec3 celula = floor(q);
	float sorteio = hash3(celula);
	if (sorteio < 1.0 - densidade_estrelas) {
		return 0.0;
	}
	vec3 centro = celula + 0.25 + 0.5 * vec3(hash3(celula + 1.7), hash3(celula + 4.1), hash3(celula + 9.3));
	float dist = length(q - centro);
	float tam = 0.2 + 0.25 * fract(sorteio * 91.7);
	return smoothstep(tam, tam * 0.25, dist) * (0.5 + 0.5 * fract(sorteio * 57.3));
}

float ruido(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}

float fbm(vec2 p) {
	float v = 0.0;
	float a = 0.5;
	for (int i = 0; i < 4; i++) {
		v += ruido(p) * a;
		p = p * 2.03 + vec2(1.7, 9.2);
		a *= 0.5;
	}
	return v;
}

void sky() {
	vec3 d = EYEDIR;
	float y = d.y;
	float a = smoothstep(0.0, altura_faixa_quente, y);
	float b = smoothstep(altura_faixa_quente, altura_meio, y);
	vec3 cor = mix(mix(cor_horizonte, cor_meio, a), cor_zenite, b);

	// Brilho quente fraquinho perto do sol (que está baixo).
	float sol = max(dot(d, LIGHT0_DIRECTION), 0.0);
	cor += cor_horizonte * pow(sol, 6.0) * forca_brilho_sol * (1.0 - b);

	// Estrelas (só no alto; as nuvens cobrem em seguida).
	float brilho_estrela = 0.0;
	if (y > 0.05 && densidade_estrelas > 0.0) {
		brilho_estrela = estrelas(d) * smoothstep(0.05, 0.4, y) * brilho_estrelas;
		cor = mix(cor, cor_estrela, clamp(brilho_estrela, 0.0, 1.0));
	}

	// Nuvens projetadas num "teto" plano: ficam esticadas perto do horizonte, como no real.
	if (y > 0.0) {
		vec2 uv = d.xz / (y + 0.12) * escala_nuvens;
		float n = fbm(uv);
		float m = smoothstep(cobertura, cobertura + 0.25, n);
		float sombra = smoothstep(cobertura, cobertura + 0.4, fbm(uv + vec2(0.15, 0.1)));
		vec3 nuvem = mix(cor_nuvem, cor_nuvem_sombra, sombra * 0.8);
		float some_horizonte = smoothstep(0.0, 0.08, y);
		cor = mix(cor, nuvem, m * opacidade_nuvens * some_horizonte);
	} else {
		cor = mix(cor_horizonte, cor_abaixo, smoothstep(0.0, -0.15, y));
	}
	COLOR = cor;
}
