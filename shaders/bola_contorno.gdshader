// Contorno claro da bola com espessura constante na tela (casca invertida).
shader_type spatial;
render_mode unshaded, cull_front, depth_draw_always;

uniform vec4 cor : source_color = vec4(1.0, 0.98, 0.9, 1.0);
uniform float espessura_px = 1.6;

void vertex() {
	vec4 clip = PROJECTION_MATRIX * MODELVIEW_MATRIX * vec4(VERTEX, 1.0);
	vec3 n_view = normalize(MODELVIEW_NORMAL_MATRIX * NORMAL);
	vec2 dir = normalize(n_view.xy);
	clip.xy += dir * espessura_px * 2.0 / VIEWPORT_SIZE * clip.w;
	POSITION = clip;
}

void fragment() {
	ALBEDO = cor.rgb;
	ALPHA = cor.a;
}
