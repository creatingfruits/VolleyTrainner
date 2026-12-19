## Identificação discreta de um atleta em primeira pessoa: anel fino na cor do time embaixo
## dos pés (fica no chão mesmo quando ele salta) + etiqueta curta flutuando acima da cabeça
## ("LEV", "PE", "PD", "LÍB"). Quem chama cria um por atleta e põe como filho do corpo.
class_name AnelTime
extends Node3D

## Raio e espessura do anel (m) e transparência (bem discreto).
const RAIO := 0.5
const LARGURA := 0.045
const ALFA_ANEL := 0.6
const LADO_PLANO := 1.2
## Altura da etiqueta acima da origem do corpo (pés), em m.
@export var altura_etiqueta := 2.2
## Fonte da etiqueta (px) e tamanho na tela (tamanho fixo, lê igual perto e longe).
const FONTE_ETIQUETA := 26
const PIXEL_ETIQUETA := 0.0016
const ALFA_ETIQUETA := 0.9

var _plano: MeshInstance3D
var _mat: ShaderMaterial
var _etiqueta: Label3D
## Segunda etiqueta (embaixo da primeira): o humor do atleta, na cor do humor.
var _humor: Label3D
const FONTE_HUMOR := 20
## Deslocamento (px da etiqueta) do humor para baixo da sigla: em pixels, fica igual perto e longe.
const DESCE_HUMOR_PX := 26.0


func _init() -> void:
	_mat = DesenhoChao.criar_material(false)
	_plano = DesenhoChao.criar_plano(LADO_PLANO, _mat)
	# O anel não herda a posição do corpo: fica sempre no chão (atualizado no _process).
	_plano.top_level = true
	add_child(_plano)
	_mat.set_shader_parameter("raio_a", RAIO)
	_mat.set_shader_parameter("largura_a", LARGURA)
	_etiqueta = DesenhoChao.criar_rotulo(FONTE_ETIQUETA, PIXEL_ETIQUETA, DesenhoChao.COR_OURO)
	_etiqueta.position.y = altura_etiqueta
	add_child(_etiqueta)
	_humor = DesenhoChao.criar_rotulo(FONTE_HUMOR, PIXEL_ETIQUETA, DesenhoChao.COR_OURO)
	_humor.position.y = altura_etiqueta
	_humor.offset.y = -DESCE_HUMOR_PX
	_humor.visible = false
	add_child(_humor)


## Cor do time e texto curto da etiqueta ("" esconde a etiqueta).
func configurar(cor: Color, texto: String) -> void:
	_mat.set_shader_parameter("cor_a", Color(cor, ALFA_ANEL))
	_etiqueta.text = texto
	_etiqueta.modulate = Color(cor, ALFA_ETIQUETA)
	_etiqueta.visible = texto != ""
	_etiqueta.position.y = altura_etiqueta


## Nome do humor embaixo da etiqueta ("" esconde).
func configurar_humor(texto: String, cor: Color) -> void:
	_humor.text = texto
	_humor.modulate = Color(cor, ALFA_ETIQUETA)
	_humor.visible = texto != ""


func mostrar_etiqueta(sim: bool) -> void:
	_etiqueta.visible = sim and _etiqueta.text != ""
	_humor.visible = sim and _humor.text != ""


func _process(_dt: float) -> void:
	if not is_inside_tree():
		return
	var p := global_position
	_plano.global_position = Vector3(p.x, DesenhoChao.ALTURA_CHAO, p.z)
