## Treino Livre (Etapa 1): o jogador anda pela quadra e pede lançamentos
## de teste (saque por baixo, flutuante, viagem e ataque) para observar a
## física real da bola, a sombra e onde ela cai (dentro/fora).
class_name TreinoLivre
extends Node

signal mensagem(texto: String)

enum Tipo { POR_BAIXO, FLUTUANTE, VIAGEM, ATAQUE }
const NOMES := ["Saque por baixo", "Saque flutuante", "Saque viagem", "Ataque"]

var config: ConfigLancamentos
var quadra: ConfigQuadra
var bola: Bola
var lancador: CorpoBoneco
var tipo := Tipo.FLUTUANTE

var _rng := RandomNumberGenerator.new()
var _espera := -1.0
var _recolher := -1.0
var _pendente := {}
var _ja_quicou := false


func _init(cfg: ConfigLancamentos, cfg_quadra: ConfigQuadra, a_bola: Bola, boneco: CorpoBoneco) -> void:
	config = cfg
	quadra = cfg_quadra
	bola = a_bola
	lancador = boneco
	_rng.randomize()


func proximo_tipo() -> String:
	tipo = (tipo + 1) % NOMES.size() as Tipo
	return NOMES[tipo]


func nome_tipo() -> String:
	return NOMES[tipo]


## Prepara o lançamento: posiciona o "sacador" e espera um pouco (como no jogo real).
func pedir_lancamento() -> void:
	if _espera >= 0.0:
		return
	bola.recolher()
	_pendente = _planejar(tipo)
	var origem: Vector3 = _pendente["origem"]
	lancador.position = Vector3(origem.x, 0.0, origem.z - 0.35)
	lancador.look_at(Vector3(_pendente["alvo"].x, 0.0, _pendente["alvo"].z), Vector3.UP, true)
	_espera = config.tempo_preparacao
	mensagem.emit(NOMES[tipo] + "…")


func _physics_process(dt: float) -> void:
	if _espera >= 0.0:
		_espera -= dt
		if _espera < 0.0:
			_executar()
	if bola.ativa:
		_acompanhar(dt)


func _executar() -> void:
	var p := _pendente
	bola.lancar(p["origem"], p["velocidade"], p["giro"], _rng.randi())
	_ja_quicou = false
	_recolher = -1.0
	var kmh: float = p["velocidade"].length() * 3.6
	mensagem.emit("%s — %d km/h" % [NOMES[tipo], roundi(kmh)])


func _acompanhar(dt: float) -> void:
	var f := bola.fisica
	if not _ja_quicou and f.teve_evento(FisicaBola.Evento.TOCOU_CHAO):
		_ja_quicou = true
		var dentro := quadra.ponto_dentro(f.ponto_chao)
		mensagem.emit("Caiu %s" % ("DENTRO" if dentro else "FORA"))
		_recolher = config.tempo_recolher
	if _recolher >= 0.0:
		_recolher -= dt
		if _recolher < 0.0:
			bola.recolher()


func _planejar(t: Tipo) -> Dictionary:
	var c := config
	var alvo := Vector3(_rng.randf_range(-c.alvo_x_max, c.alvo_x_max), 0.0,
		_rng.randf_range(c.alvo_z_min, c.alvo_z_max))
	var z_saque := -quadra.meio_comprimento() - c.recuo_saque
	var x := _rng.randf_range(-c.faixa_x_origem, c.faixa_x_origem)
	var origem := Vector3.ZERO
	var vel := Vector3.ZERO
	var giro := Vector3.ZERO
	var cb := bola.config_bola
	alvo.y = bola.fisica.raio()
	match t:
		Tipo.POR_BAIXO:
			origem = Vector3(x, c.baixo_altura_contato, z_saque)
			vel = FisicaBola.resolver_por_altura(cb, quadra, origem, alvo, c.baixo_apice)
		Tipo.FLUTUANTE:
			origem = Vector3(x, c.flutuante_altura_contato, z_saque)
			vel = FisicaBola.resolver_lancamento(cb, quadra, origem, alvo,
				_rng.randf_range(c.flutuante_vel_min, c.flutuante_vel_max))
		Tipo.VIAGEM:
			origem = Vector3(x, c.viagem_altura_contato, z_saque + 0.5)
			giro = _giro_para_frente(origem, alvo, _rng.randf_range(c.viagem_giro_rps_min, c.viagem_giro_rps_max))
			vel = FisicaBola.resolver_lancamento(cb, quadra, origem, alvo,
				_rng.randf_range(c.viagem_vel_min, c.viagem_vel_max), giro)
		Tipo.ATAQUE:
			origem = Vector3(x * 0.8, c.ataque_altura_contato, -c.ataque_distancia_rede)
			giro = _giro_para_frente(origem, alvo, c.ataque_giro_rps)
			vel = FisicaBola.resolver_lancamento(cb, quadra, origem, alvo,
				_rng.randf_range(c.ataque_kmh_min, c.ataque_kmh_max) / 3.6, giro)
	return {"origem": origem, "alvo": alvo, "velocidade": vel, "giro": giro}


## Giro "para frente" (topspin): eixo horizontal perpendicular à direção do voo.
func _giro_para_frente(origem: Vector3, alvo: Vector3, rps: float) -> Vector3:
	var dir := Vector3(alvo.x - origem.x, 0.0, alvo.z - origem.z).normalized()
	return Vector3.UP.cross(dir) * rps * TAU
