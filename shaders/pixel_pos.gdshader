// Pós-processamento do mundo pixelado: dessatura, tinge de frio,
// aplica dithering ordenado (Bayer 4x4) e posteriza a paleta.
// Roda sobre a imagem em baixa resolução, antes da ampliação "nearest".
shader_type canvas_item;

uniform float niveis = 10.0;
uniform float saturacao = 0.85;
uniform bool usar_dither = true;
uniform float forca_dither = 0.6;
uniform vec3 tinta = vec3(0.95, 0.97, 1.04);
// Escurece as bordas da tela (0 desliga).
uniform float vinheta = 0.0;

float bayer4(ivec2 p) {
	int x = p.x & 3;
	int y = p.y & 3;
	int i = x + y * 4;
	// Matriz de Bayer 4x4 normalizada para -0,5..0,5.
	int m[16] = int[](0, 8, 2, 10, 12, 4, 14, 6, 3, 11, 1, 9, 15, 7, 13, 5);
	return (float(m[i]) + 0.5) / 16.0 - 0.5;
}

void fragment() {
	vec3 c = texture(TEXTURE, UV).rgb * tinta;
	float luz = dot(c, vec3(0.299, 0.587, 0.114));
	c = mix(vec3(luz), c, saturacao);
	vec2 borda = UV * 2.0 - 1.0;
	c *= 1.0 - vinheta * smoothstep(0.55, 1.45, length(borda * vec2(0.85, 1.0)));
	float passos = max(niveis - 1.0, 1.0);
	float d = 0.0;
	if (usar_dither) {
		ivec2 p = ivec2(floor(UV / TEXTURE_PIXEL_SIZE));
		d = bayer4(p) * forca_dither;
	}
	c = floor(c * passos + 0.5 + d) / passos;
	COLOR = vec4(clamp(c, 0.0, 1.0), 1.0);
}
