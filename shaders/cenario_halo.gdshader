// Halo suave das lâmpadas dos postes: quad que sempre encara a câmera (billboard feito à mão,
// pois todos os halos ficam numa malha só). Cada vértice guarda o centro; o UV diz o canto.
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled;

uniform vec4 cor : source_color = vec4(0.82, 0.9, 1.0, 0.3);
uniform float tamanho = 2.0;

void vertex() {
	vec2 c = UV * 2.0 - 1.0;
	vec3 deslocamento = mat3(INV_VIEW_MATRIX) * vec3(c * tamanho * 0.5, 0.0);
	VERTEX += inverse(mat3(MODEL_MATRIX)) * deslocamento;
}

void fragment() {
	float d = length(UV * 2.0 - 1.0);
	float a = clamp(1.0 - d, 0.0, 1.0);
	ALBEDO = cor.rgb;
	ALPHA = a * a * a * cor.a;
}
