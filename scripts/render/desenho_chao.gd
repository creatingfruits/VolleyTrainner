## Ajudante compartilhado dos marcadores de feedback: desenha anéis, ponto central e "X" no chão
## com um único shader sobre um plano (traço nítido e com antisserrilhado em qualquer tamanho,
## sem gerar malha nova a cada quadro). Também guarda a camada nítida (da bola) e as cores do jogo.
class_name DesenhoChao
extends RefCounted

## Paleta do jogo (mesma das telas): nosso time = ouro/azul-marinho, adversário = branco/coral.
const COR_MARINHO := Color("141b2e")
const COR_OURO := Color("d9b45a")
const COR_TEXTO := Color("c9cfe0")
const COR_BRANCO := Color("f2f4fa")
const COR_CORAL := Color("e07a5f")
## Contorno escuro fino em volta dos traços (lê bem em chão claro ou escuro).
const COR_CONTORNO := Color(0.05, 0.07, 0.13, 0.65)
const LARGURA_CONTORNO := 0.02
## Altura do plano acima do chão (m), para não brigar com a quadra.
const ALTURA_CHAO := 0.03
## Prioridade de desenho (fica por cima da sombra da bola).
const PRIORIDADE := 10
## Contorno dos rótulos 3D: fração do tamanho da fonte, com um mínimo (px).
const FRACAO_CONTORNO_ROTULO := 0.25
const CONTORNO_ROTULO_MIN := 4

const _CODIGO := """
shader_type spatial;
render_mode unshaded, cull_disabled, blend_mix, depth_draw_never, shadows_disabled%s;

uniform float tamanho = 4.0;
uniform vec4 cor_a : source_color = vec4(1.0, 1.0, 1.0, 0.0);
uniform float raio_a = 0.5;
uniform float largura_a = 0.06;
uniform vec4 cor_b : source_color = vec4(1.0, 1.0, 1.0, 0.0);
uniform float raio_b = 1.0;
uniform float largura_b = 0.06;
uniform vec4 cor_ponto : source_color = vec4(1.0, 1.0, 1.0, 0.0);
uniform float raio_ponto = 0.08;
uniform vec4 cor_x : source_color = vec4(1.0, 1.0, 1.0, 0.0);
uniform float tamanho_x = 0.4;
uniform float largura_x = 0.09;
uniform vec4 cor_contorno : source_color = vec4(0.05, 0.07, 0.13, 0.65);
uniform float largura_contorno = 0.02;
uniform float alfa = 1.0;

// Empilha 'cima' sobre 'base' (alfa normal).
vec4 sobre(vec4 base, vec4 cima) {
	float a = cima.a + base.a * (1.0 - cima.a);
	vec3 c = (cima.rgb * cima.a + base.rgb * base.a * (1.0 - cima.a)) / max(a, 0.0001);
	return vec4(c, a);
}

// Desenha uma forma pela distância com sinal 'd' (contorno escuro + preenchimento).
vec4 forma(vec4 base, float d, vec4 cor) {
	float aa = max(fwidth(d), 0.0005);
	float cheio = 1.0 - smoothstep(-aa, aa, d);
	float borda = 1.0 - smoothstep(-aa, aa, d - largura_contorno);
	base = sobre(base, vec4(cor_contorno.rgb, cor_contorno.a * borda * cor.a));
	return sobre(base, vec4(cor.rgb, cheio * cor.a));
}

float caixa(vec2 p, vec2 b) {
	vec2 q = abs(p) - b;
	return length(max(q, 0.0)) + min(max(q.x, q.y), 0.0);
}

void fragment() {
	vec2 p = (UV - 0.5) * tamanho;
	vec4 c = vec4(0.0);
	c = forma(c, abs(length(p) - raio_b) - largura_b * 0.5, cor_b);
	c = forma(c, abs(length(p) - raio_a) - largura_a * 0.5, cor_a);
	c = forma(c, length(p) - raio_ponto, cor_ponto);
	vec2 r = vec2(p.x + p.y, p.y - p.x) * 0.70710678;
	vec2 meia = vec2(tamanho_x, largura_x * 0.5);
	float dx = min(caixa(r, meia), caixa(r.yx, meia)) - largura_x * 0.25;
	c = forma(c, dx, cor_x);
	ALBEDO = c.rgb;
	ALPHA = c.a * alfa;
}
"""

static var _shader_por_cima: Shader
static var _shader_com_profundidade: Shader


## Máscara da camada nítida (a da bola, desenhada em resolução cheia por cima do mundo pixelado).
static func camada_nitida() -> int:
	return 1 << (PipelinePixel.CAMADA_BOLA - 1)


## Material novo (uniforms próprios) que compartilha o shader. `por_cima` = ignora profundidade
## (sempre visível, até atrás de jogadores); senão os jogadores (oclusores) escondem o desenho.
static func criar_material(por_cima: bool) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = _shader(por_cima)
	m.render_priority = PRIORIDADE
	m.set_shader_parameter("cor_contorno", COR_CONTORNO)
	m.set_shader_parameter("largura_contorno", LARGURA_CONTORNO)
	return m


## Plano deitado no chão (lado = `tamanho` m) já na camada nítida, com o material dado.
static func criar_plano(tamanho: float, material: ShaderMaterial) -> MeshInstance3D:
	var plano := PlaneMesh.new()
	plano.size = Vector2(tamanho, tamanho)
	var mi := MeshInstance3D.new()
	mi.mesh = plano
	mi.material_override = material
	mi.layers = camada_nitida()
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.position.y = ALTURA_CHAO
	material.set_shader_parameter("tamanho", tamanho)
	return mi


static func _shader(por_cima: bool) -> Shader:
	if por_cima:
		if _shader_por_cima == null:
			_shader_por_cima = Shader.new()
			_shader_por_cima.code = _CODIGO % ", depth_test_disabled"
		return _shader_por_cima
	if _shader_com_profundidade == null:
		_shader_com_profundidade = Shader.new()
		_shader_com_profundidade.code = _CODIGO % ""
	return _shader_com_profundidade


## Rótulo 3D padrão dos marcadores (sempre de frente, contorno escuro, tamanho fixo na tela).
static func criar_rotulo(tamanho_fonte: int, tamanho_pixel: float, cor: Color) -> Label3D:
	var r := Label3D.new()
	r.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	r.fixed_size = true
	r.font_size = tamanho_fonte
	r.pixel_size = tamanho_pixel
	r.outline_size = maxi(CONTORNO_ROTULO_MIN, roundi(tamanho_fonte * FRACAO_CONTORNO_ROTULO))
	r.outline_modulate = COR_MARINHO
	r.modulate = cor
	r.no_depth_test = true
	r.layers = camada_nitida()
	r.render_priority = PRIORIDADE + 2
	r.outline_render_priority = PRIORIDADE + 1
	return r


## Põe o nó num ponto do mundo (funciona também antes de entrar na árvore).
static func posicionar(no: Node3D, p: Vector3) -> void:
	if no.is_inside_tree():
		no.global_position = p
	else:
		no.position = p
