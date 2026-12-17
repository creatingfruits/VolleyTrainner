## Liga os acontecimentos da partida às Estatisticas: decide o resultado de cada saque, ataque,
## bloqueio, levantamento e defesa (no toque seguinte ou no ponto), e mede timing, posicionamento
## e leitura do jogador humano.
class_name RegistroEstatisticas
extends RefCounted

## Velocidade abaixo da qual um ataque conta como largada (m/s).
const VEL_LARGADA := 12.0
## Profundidade (m a partir da rede) a partir da qual o levantamento é "de fundo".
const PROFUNDIDADE_FUNDO := 2.5
## |x| (m) a partir do qual o levantamento vai para uma ponta.
const X_PONTA := 1.5
## Bola atacada que cai a até esta distância (m) de um defensor conta como defesa que ele não fez.
const RAIO_DEFESA := 3.0
## Leitura: só conta se a bola atacada cair a até esta distância (m) do jogador,
## e ele precisa ter se aproximado pelo menos isto (m) da queda desde o salto do atacante.
const RAIO_LEITURA := 4.0
const APROXIMACAO_LEITURA := 0.3

var est: Estatisticas
var contexto: ContextoJogo
var formacao: Formacao4x4
var jogador: Atleta
var cerebros: Dictionary  # Atleta -> CerebroBot (para ler a intenção do atacante)

var _saque := {}  # {id, lado}
var _ataque := {}  # {id, lado, largada, pelo_bloqueio}
var _bloqueio := {}  # {id, lado}
var _levantamento := {}  # {id, lado, destino}
var _defesa := {}  # {id, lado, peixinho}
var _pos_jogador_no_salto := Vector3.INF
## Sinal corporal do último atacante adversário (texto para o feedback da defesa).
var ultimo_sinal := ""
## Último feedback de leitura para mostrar na tela ("" = nada novo).
var feedback_leitura := ""


func _init(estatisticas: Estatisticas, ctx: ContextoJogo, form: Formacao4x4, humano: Atleta,
		brains: Dictionary) -> void:
	est = estatisticas
	contexto = ctx
	formacao = form
	jogador = humano
	cerebros = brains


func novo_rally() -> void:
	_saque.clear()
	_ataque.clear()
	_bloqueio.clear()
	_levantamento.clear()
	_defesa.clear()
	_pos_jogador_no_salto = Vector3.INF


## Atacante adversário saltou: guarda onde o jogador estava (para medir a leitura).
func ao_salto(a: Atleta) -> void:
	if a.lado != jogador.lado and a.acao != Atleta.Acao.BLOQUEIO:
		_pos_jogador_no_salto = jogador.posicao_fisica()


## Chamar a cada contato, depois de atualizar o contexto. `anterior`/`acao_anterior` = toque antes deste.
func ao_contato(a: Atleta, res: Contato.Resultado, tipo: int, anterior: Atleta,
		acao_anterior: int, fisica: FisicaBola) -> void:
	est.registrar_qualidade_contato(a.id_jogador, res.qualidade)
	_resolver_pendentes(a, res)
	if tipo == Arbitro.Tipo.SAQUE:
		_saque = {"id": a.id_jogador, "lado": a.lado}
		if a.lado != jogador.lado:
			_registrar_posicao(Estatisticas.MomentoPosicao.RECEPCAO,
				formacao.posicao(formacao.recepcao, contexto.papel(jogador), jogador.lado))
		return
	if res.e_bloqueio:
		_bloqueio = {"id": a.id_jogador, "lado": a.lado}
		if not _ataque.is_empty():
			_ataque["pelo_bloqueio"] = true
		_timing(a, Estatisticas.TipoTiming.BLOQUEIO)
		return
	var veio_de_ataque := anterior != null and anterior.lado != a.lado \
		and acao_anterior == Atleta.Acao.ATAQUE
	if veio_de_ataque:
		_defesa = {"id": a.id_jogador, "lado": a.lado, "peixinho": res.acao == Atleta.Acao.PEIXINHO}
	if res.acao == Atleta.Acao.ATAQUE:
		_ao_ataque(a, res, fisica)
	elif contexto.toques_lado == 2:
		_levantamento = {"id": a.id_jogador, "lado": a.lado, "destino": _destino(a.lado, fisica)}


func _ao_ataque(a: Atleta, res: Contato.Resultado, fisica: FisicaBola) -> void:
	_ataque = {"id": a.id_jogador, "lado": a.lado, "pelo_bloqueio": false,
		"largada": res.velocidade.length() < VEL_LARGADA}
	_timing(a, Estatisticas.TipoTiming.ATAQUE)
	if a.lado == jogador.lado:
		return
	# Ataque adversário: posição de defesa do jogador e leitura da direção.
	var x_local := a.posicao_fisica().x * jogador.lado
	_registrar_posicao(Estatisticas.MomentoPosicao.DEFESA,
		formacao.posicao(formacao.defesa_para(x_local), contexto.papel(jogador), jogador.lado))
	ultimo_sinal = ""
	if cerebros.has(a) and cerebros[a].has_method("descrever_sinal"):
		ultimo_sinal = cerebros[a].descrever_sinal()
	_ler(fisica)


## A bola caía perto do jogador? Então ver se ele se mexeu para o lado certo antes do golpe.
func _ler(fisica: FisicaBola) -> void:
	if _pos_jogador_no_salto == Vector3.INF:
		return
	var queda: Vector3 = fisica.prever_queda()["ponto"]
	var agora := jogador.posicao_fisica()
	if _dist_xz(agora, queda) > RAIO_LEITURA:
		return
	var acertou := _dist_xz(_pos_jogador_no_salto, queda) - _dist_xz(agora, queda) >= APROXIMACAO_LEITURA
	est.registrar_leitura(jogador.id_jogador, acertou, ultimo_sinal)
	if ultimo_sinal != "":
		feedback_leitura = ("Boa leitura: " if acertou else "Leia o atacante: ") + ultimo_sinal
	_pos_jogador_no_salto = Vector3.INF


func _resolver_pendentes(a: Atleta, res: Contato.Resultado) -> void:
	if not _saque.is_empty() and a.lado != _saque["lado"]:
		est.registrar_saque(_saque["id"], Estatisticas.ResultadoSaque.EM_JOGO)
		_saque.clear()
	if not _levantamento.is_empty():
		var virou: bool = a.lado == _levantamento["lado"] and res.acao == Atleta.Acao.ATAQUE
		est.registrar_levantamento(_levantamento["id"], _levantamento["destino"], virou)
		_levantamento.clear()
	if res.e_bloqueio:
		return  # ataque e defesa se resolvem depois do bloqueio
	if not _ataque.is_empty():
		est.registrar_ataque(_ataque["id"], Estatisticas.ResultadoAtaque.EM_JOGO, _ataque["largada"])
		_ataque.clear()
	if not _bloqueio.is_empty():
		est.registrar_bloqueio(_bloqueio["id"], Estatisticas.ResultadoBloqueio.AMORTECIDO)
		_bloqueio.clear()
	if not _defesa.is_empty():
		est.registrar_defesa(_defesa["id"], a.lado == _defesa["lado"], _defesa["peixinho"])
		_defesa.clear()


## Ponto marcado: fecha tudo o que estava pendente conforme quem venceu e por quê.
func ao_ponto(vencedor: int, motivo: int, fisica: FisicaBola) -> void:
	var no_chao := motivo == Arbitro.Motivo.BOLA_NO_CHAO_DENTRO
	if not _saque.is_empty():
		var ace: bool = vencedor == _saque["lado"]
		est.registrar_saque(_saque["id"],
			Estatisticas.ResultadoSaque.ACE if ace else Estatisticas.ResultadoSaque.ERRO)
		if ace and no_chao:
			var r := _mais_perto(-_saque["lado"], fisica.ponto_chao, INF)
			if r != null:
				est.registrar_recepcao(r.id_jogador, "ERRO")
	if not _levantamento.is_empty():
		est.registrar_levantamento(_levantamento["id"], _levantamento["destino"], false)
	if not _ataque.is_empty():
		var lado_ataque: int = _ataque["lado"]
		est.registrar_ataque(_ataque["id"], _resultado_ataque(vencedor, motivo), _ataque["largada"])
		if vencedor == lado_ataque and no_chao and not _ataque["pelo_bloqueio"] and _defesa.is_empty():
			var d := _mais_perto(-lado_ataque, fisica.ponto_chao, RAIO_DEFESA)
			if d != null:
				est.registrar_defesa(d.id_jogador, false)
	if not _bloqueio.is_empty():
		var lado_b: int = _bloqueio["lado"]
		var r_b := Estatisticas.ResultadoBloqueio.AMORTECIDO
		if vencedor == lado_b and no_chao:
			r_b = Estatisticas.ResultadoBloqueio.PONTO
		elif vencedor != lado_b and motivo == Arbitro.Motivo.TOQUE_NA_REDE:
			r_b = Estatisticas.ResultadoBloqueio.ERRO_REDE
		elif vencedor != lado_b and motivo == Arbitro.Motivo.INVASAO:
			r_b = Estatisticas.ResultadoBloqueio.ERRO_INVASAO
		elif vencedor != lado_b:
			r_b = Estatisticas.ResultadoBloqueio.EXPLORADO
		est.registrar_bloqueio(_bloqueio["id"], r_b)
	if not _defesa.is_empty():
		est.registrar_defesa(_defesa["id"], false, _defesa["peixinho"])
	novo_rally()


func _resultado_ataque(vencedor: int, motivo: int) -> int:
	if vencedor == _ataque["lado"]:
		return Estatisticas.ResultadoAtaque.PONTO
	if _ataque["pelo_bloqueio"]:
		return Estatisticas.ResultadoAtaque.BLOQUEADO
	match motivo:
		Arbitro.Motivo.NAO_PASSOU_REDE, Arbitro.Motivo.TOQUE_NA_REDE, Arbitro.Motivo.POR_BAIXO_DA_REDE:
			return Estatisticas.ResultadoAtaque.ERRO_REDE
	return Estatisticas.ResultadoAtaque.ERRO_FORA


## Erro de timing do salto (só o jogador): quanto tempo depois do pico ele bateu (ms; negativo = cedo).
func _timing(a: Atleta, tipo: int) -> void:
	if a != jogador or a.no_chao():
		return
	var g: float = ProjectSettings.get_setting("physics/3d/default_gravity", 9.8)
	est.registrar_timing(a.id_jogador, tipo, -a.velocidade.y / g * 1000.0)


func _registrar_posicao(momento: int, ideal: Vector3) -> void:
	est.registrar_posicionamento(jogador.id_jogador, momento, _dist_xz(jogador.posicao_fisica(), ideal))


## Para onde foi o levantamento, pela queda prevista (no referencial do time que levantou).
func _destino(lado: int, fisica: FisicaBola) -> int:
	var p: Vector3 = fisica.prever_queda()["ponto"]
	if p.z * lado > PROFUNDIDADE_FUNDO:
		return Estatisticas.DestinoLevantamento.FUNDO
	var x_local := p.x * lado
	if x_local < -X_PONTA:
		return Estatisticas.DestinoLevantamento.ESQUERDA
	if x_local > X_PONTA:
		return Estatisticas.DestinoLevantamento.DIREITA
	return Estatisticas.DestinoLevantamento.MEIO


func _mais_perto(lado: int, ponto: Vector3, raio: float) -> Atleta:
	var melhor: Atleta = null
	var melhor_d := raio
	for a in contexto.atletas_do_lado(lado):
		var d := _dist_xz(a.posicao_fisica(), ponto)
		if d < melhor_d:
			melhor_d = d
			melhor = a
	return melhor


static func _dist_xz(p: Vector3, q: Vector3) -> float:
	return Vector2(p.x - q.x, p.z - q.z).length()
