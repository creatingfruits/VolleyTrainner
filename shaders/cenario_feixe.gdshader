// Feixe de luz dos postes ("hora azul" com um pouco de névoa): cone aberto, aditivo e sem escrever
// profundidade. Some na direção do chão e nas bordas (onde o cone fica de lado para a câmera) e tem
// uma poeirinha brilhante descendo devagar dentro dele. UV.y = 0 na lâmpada, 1 no chão.
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled;

uniform vec4 cor : source_color = vec4(0.8, 0.88, 1.0, 0.07);
// Expoente da suavização das bordas (maior = borda mais macia).
uniform float suavidade_borda = 1.6;
// Poeira: brilho extra, tamanho das células (por metro), velocidade de queda (m/s) e fração de células acesas.
uniform float brilho_poeira = 0.6;
uniform float escala_poeira = 7.0;
uniform float vel_poeira = 0.12;
uniform float fracao_poeira = 0.06;

varying vec3 pos_mundo;

void vertex() {
	pos_mundo = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

float hash13(vec3 p) {
	p = fract(p * 0.1031);
	p += dot(p, p.zyx + 31.32);
	return fract((p.x + p.y) * p.z);
}

void fragment() {
	float alt = clamp(UV.y, 0.0, 1.0);
	float queda = pow(1.0 - alt, 1.6) * smoothstep(0.0, 0.06, alt);
	float borda = pow(abs(dot(normalize(NORMAL), normalize(VIEW))), suavidade_borda);
	// Poeira: células 3D descendo; cada célula acesa vira um pontinho que pisca devagar.
	vec3 q = pos_mundo * escala_poeira + vec3(0.0, TIME * vel_poeira * escala_poeira, 0.0);
	vec3 celula = floor(q);
	float sorteio = hash13(celula);
	float ponto = 0.0;
	if (sorteio < fracao_poeira) {
		vec3 dentro = fract(q) - 0.5;
		float pisca = 0.5 + 0.5 * sin(TIME * 2.0 + sorteio * 60.0);
		ponto = smoothstep(0.22, 0.0, length(dentro.xy)) * pisca;
	}
	ALBEDO = cor.rgb;
	ALPHA = cor.a * queda * (borda + ponto * brilho_poeira);
}
