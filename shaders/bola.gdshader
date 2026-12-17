// Bola em amarelo/branco quente com gomos (ajudam a ver o giro e a "flutuação").
// Transparente só para poder ser escondida atrás dos jogadores (oclusores).
shader_type spatial;
render_mode depth_draw_always, cull_back, diffuse_lambert, specular_disabled;

uniform vec3 cor_a : source_color = vec3(1.0, 0.82, 0.32);
uniform vec3 cor_b : source_color = vec3(1.0, 0.96, 0.86);
uniform float gomos = 3.0;
uniform float brilho_proprio = 0.35;

varying vec3 p_obj;

void vertex() {
	p_obj = VERTEX;
}

void fragment() {
	vec3 n = normalize(p_obj);
	// Três faixas por eixo, como os painéis de uma bola de vôlei.
	float f = step(0.0, sin(atan(n.y, n.x) * gomos)) ;
	float g = step(0.0, sin(atan(n.z, n.y) * gomos));
	vec3 cor = mix(cor_a, cor_b, abs(f - g));
	ALBEDO = cor;
	EMISSION = cor * brilho_proprio;
	ALPHA = 1.0;
}
