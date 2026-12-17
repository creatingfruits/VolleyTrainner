// Alambrado (tela de losangos) em quads simples. UV em metros. De longe vira um véu translúcido.
shader_type spatial;
render_mode blend_mix, cull_disabled, diffuse_lambert, specular_disabled, depth_draw_never;

uniform vec3 cor_arame : source_color;
uniform float tamanho_losango = 0.06;
uniform float espessura_arame = 0.004;
uniform float opacidade_longe = 0.22;

void fragment() {
	// Gira 45° para virar losango.
	vec2 r = vec2(UV.x + UV.y, UV.x - UV.y) * 0.70710678 / tamanho_losango;
	vec2 fw = max(fwidth(r), vec2(1e-5));
	vec2 d = 0.5 - abs(fract(r) - 0.5);
	float meia = espessura_arame / tamanho_losango * 0.5;
	vec2 m = max(vec2(meia), fw * 0.5);
	vec2 l = clamp((m - d) / fw + 0.5, 0.0, 1.0) * (meia / m);
	float fio = clamp(max(l.x, l.y) * 3.0, 0.0, 1.0);
	float longe = smoothstep(0.25, 0.7, max(fw.x, fw.y));
	ALBEDO = cor_arame;
	ALPHA = mix(fio, opacidade_longe, longe);
	ROUGHNESS = 0.6;
	METALLIC = 0.3;
}
