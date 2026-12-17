// Contorno escuro dos atletas (casca invertida): a malha é inflada ao longo da normal numa
// distância que equivale a `espessura_px` pixels na tela (sobrevive ao pixelado 1/3).
// (Infla em VERTEX, não em POSITION: assim funciona também com malha de esqueleto no Compatibility.)
shader_type spatial;
render_mode unshaded, cull_front, specular_disabled, shadows_disabled;

uniform vec4 cor : source_color = vec4(0.07, 0.08, 0.13, 1.0);
// Espessura em pixels do viewport onde é desenhado (no mundo pixelado, 1 px = 1 "pixelão").
uniform float espessura_px = 1.0;
// Limite da espessura em metros (perto da câmera, p. ex. mãos em 1ª pessoa).
uniform float espessura_max_mundo = 0.03;

void vertex() {
	vec4 vista = MODELVIEW_MATRIX * vec4(VERTEX, 1.0);
	float dist = PROJECTION_MATRIX[3][3] > 0.5 ? 1.0 : max(-vista.z, 0.01);
	// Tamanho de 1 pixel em metros nessa distância (abs: o Compatibility inverte o Y ao desenhar em textura).
	float px_m = 2.0 * dist / (abs(PROJECTION_MATRIX[1][1]) * VIEWPORT_SIZE.y);
	float e = min(espessura_px * px_m, espessura_max_mundo);
	VERTEX += normalize(NORMAL) * e;
}

void fragment() {
	ALBEDO = cor.rgb;
}
