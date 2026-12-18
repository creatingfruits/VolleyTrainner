// Silhuetas da torcida: cor por vértice (o alfa é a fase do balanço). Pulinhos leves, sem custo extra.
shader_type spatial;
render_mode specular_disabled, cull_back, shadows_disabled;

uniform float balanco = 0.05;
uniform float velocidade = 2.6;

void vertex() {
	float fase = COLOR.a * 6.2831;
	float pulo = max(sin(TIME * velocidade + fase), 0.0);
	VERTEX.y += pulo * balanco;
}

void fragment() {
	ALBEDO = COLOR.rgb;
	ROUGHNESS = 1.0;
}
