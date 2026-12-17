// Só escreve profundidade, sem cor: esconde a bola atrás dos jogadores
// na camada da bola (resolução cheia) sem desenhar nada.
shader_type spatial;
render_mode unshaded, depth_draw_always, cull_back;

void fragment() {
	ALBEDO = vec3(0.0);
	ALPHA = 0.0;
}
