// Sombra mole redonda embaixo de cada atleta (um MultiMesh = 1 draw call).
// A opacidade vem da cor da instância (encolhe e clareia quando o atleta pula).
shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled;

uniform vec3 cor : source_color = vec3(0.05, 0.07, 0.13);

void fragment() {
	float d = length(UV * 2.0 - 1.0);
	float a = smoothstep(1.0, 0.1, d);
	ALBEDO = cor;
	ALPHA = a * a * COLOR.a;
}
