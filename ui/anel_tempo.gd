## Anel de TEMPO no chão, no ponto onde a bola vai chegar ao jogador: um anel externo fecha
## em direção ao anel interno; quando os dois se encontram é a hora de apertar. Dentro da janela
## certa tudo fica ouro. Nítido (camada da bola) e sempre visível (ignora profundidade).
## Uso: `mostrar()` uma vez (ele mesmo conta o tempo) ou a cada quadro para ressincronizar.
class_name AnelTempo
extends Node3D

## Raio do anel interno (alvo) e raio do anel externo no início da contagem (m).
@export var raio_alvo := 0.42
@export var raio_inicial := 1.5
## Janela "aperte agora" (s antes e depois do encontro) em que o anel fica ouro.
@export var janela_ok := 0.12
## Depois de passar do ponto (s), o anel some sozinho.
@export var tempo_apos_encontro := 0.25

## Espessura dos traços (m) e raio do ponto central (m).
const LARGURA_ALVO := 0.05
const LARGURA_EXTERNO := 0.07
const RAIO_PONTO := 0.07
## Lado do plano onde o shader desenha (m): precisa caber o anel externo inteiro.
const MARGEM_PLANO := 0.3
## Cores fora e dentro da janela; o anel interno é mais apagado.
const COR_FORA := DesenhoChao.COR_BRANCO
const COR_DENTRO := DesenhoChao.COR_OURO
const ALFA_ALVO := 0.55
const ALFA_EXTERNO := 0.95
## Leve "pulo" do anel interno quando entra na janela (fração do raio).
const ESCALA_ACERTO := 0.12

var _plano: MeshInstance3D
var _mat: ShaderMaterial
var _restante := 0.0
var _total := 1.0


func _init() -> void:
	_mat = DesenhoChao.criar_material(true)
	_plano = DesenhoChao.criar_plano((raio_inicial + MARGEM_PLANO) * 2.0, _mat)
	add_child(_plano)
	_mat.set_shader_parameter("largura_a", LARGURA_ALVO)
	_mat.set_shader_parameter("largura_b", LARGURA_EXTERNO)
	_mat.set_shader_parameter("raio_ponto", RAIO_PONTO)
	visible = false


## `ponto` = onde a bola chega (só x/z contam); `tempo_restante` até o encontro; `tempo_total` da contagem.
func mostrar(ponto: Vector3, tempo_restante: float, tempo_total: float) -> void:
	DesenhoChao.posicionar(self, Vector3(ponto.x, 0.0, ponto.z))
	_restante = tempo_restante
	_total = maxf(tempo_total, 0.001)
	visible = true
	_atualizar_desenho()


func esconder() -> void:
	visible = false


## True quando o encontro dos anéis está dentro da janela (útil para testes/feedback).
func na_janela() -> bool:
	return visible and absf(_restante) <= janela_ok


## Raio atual do anel externo (m).
func raio_externo() -> float:
	var f := clampf(_restante / _total, 0.0, 1.0)
	return lerpf(raio_alvo, raio_inicial, f)


func _process(dt: float) -> void:
	if not visible:
		return
	avancar(dt)


## Avança a contagem (chamado pelo _process; público para testes).
func avancar(dt: float) -> void:
	_restante -= dt
	if _restante < -tempo_apos_encontro:
		esconder()
		return
	_atualizar_desenho()


func _atualizar_desenho() -> void:
	var dentro := absf(_restante) <= janela_ok
	var cor := COR_DENTRO if dentro else COR_FORA
	var raio_a := raio_alvo * (1.0 + (ESCALA_ACERTO if dentro else 0.0))
	_mat.set_shader_parameter("raio_a", raio_a)
	_mat.set_shader_parameter("cor_a", Color(COR_DENTRO, 1.0 if dentro else ALFA_ALVO))
	_mat.set_shader_parameter("raio_b", raio_externo())
	_mat.set_shader_parameter("cor_b", Color(cor, ALFA_EXTERNO))
	_mat.set_shader_parameter("cor_ponto", Color(cor, 1.0))
