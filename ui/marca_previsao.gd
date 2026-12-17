## Marca no chão de onde a bola vai cair (a previsão da física): anel suave ouro se cai no
## nosso lado, coral se cai do lado deles. Dá a noção de distância/profundidade da bola que a
## primeira pessoa não tem. Respeita profundidade (os jogadores escondem a marca).
class_name MarcaPrevisao
extends Node3D

const RAIO_ANEL := 0.4
const LARGURA_ANEL := 0.045
const RAIO_PONTO := 0.06
const LADO_PLANO := 1.2
const ALFA_ANEL := 0.8

var _mat: ShaderMaterial


func _init() -> void:
	_mat = DesenhoChao.criar_material(false)
	add_child(DesenhoChao.criar_plano(LADO_PLANO, _mat))
	_mat.set_shader_parameter("raio_a", RAIO_ANEL)
	_mat.set_shader_parameter("largura_a", LARGURA_ANEL)
	_mat.set_shader_parameter("raio_ponto", RAIO_PONTO)
	visible = false


## `ponto` = onde a bola cai; `nosso` = no lado do jogador.
func mostrar(ponto: Vector3, nosso: bool) -> void:
	DesenhoChao.posicionar(self, Vector3(ponto.x, 0.0, ponto.z))
	var cor := DesenhoChao.COR_OURO if nosso else DesenhoChao.COR_CORAL
	_mat.set_shader_parameter("cor_a", Color(cor, ALFA_ANEL))
	_mat.set_shader_parameter("cor_ponto", Color(cor, 1.0))
	visible = true


func esconder() -> void:
	visible = false
