## Estatísticas da partida por jogador e por time, separadas por fundamento.
## O jogo informa cada lance (registrar_*); aqui só soma e calcula os índices.
## Os contadores antigos (registrar_toque, registrar_ponto_ataque...) continuam
## funcionando e aparecem em resumo() como antes.
class_name Estatisticas
extends RefCounted

enum ResultadoSaque { EM_JOGO, ACE, ERRO }
enum DestinoLevantamento { ESQUERDA, MEIO, DIREITA, FUNDO }
## BLOQUEADO conta como erro do atacante. Largada é um parâmetro à parte de registrar_ataque.
enum ResultadoAtaque { EM_JOGO, PONTO, ERRO_FORA, ERRO_REDE, BLOQUEADO }
## AMORTECIDO = tocou e a bola seguiu em jogo; EXPLORADO = atacante usou o bloqueio (bola fora).
enum ResultadoBloqueio { PONTO, AMORTECIDO, EXPLORADO, ERRO_REDE, ERRO_INVASAO }
enum TipoTiming { ATAQUE, BLOQUEIO }
enum MomentoPosicao { RECEPCAO, DEFESA, COBERTURA }

const QUALIDADES_RECEPCAO := ["A", "B", "C"]
## Recepção que virou ace do adversário.
const RECEPCAO_ERRO := "ERRO"
const NOMES_DESTINO := ["esquerda", "meio", "direita", "fundo"]
const NOMES_TIMING := ["ataque", "bloqueio"]
const NOMES_MOMENTO := ["recepcao", "defesa", "cobertura"]
const NIVEIS_CONTATO := ["perfeito", "bom", "regular", "ruim"]
const CONFIG_PADRAO := preload("res://scripts/stats/config_estatisticas.gd")

var config: ConfigEstatisticas
var _jogadores := {}  # contadores antigos (compatibilidade)
var _brutos := {}  # contadores detalhados por fundamento


func _init(config_estatisticas: ConfigEstatisticas = null) -> void:
	config = config_estatisticas if config_estatisticas != null else CONFIG_PADRAO.new()


# ---------------- Registro dos lances ----------------

func registrar_saque(id_jogador: int, resultado: ResultadoSaque) -> void:
	var s: Dictionary = _bruto(id_jogador)["saque"]
	s["tentativas"] += 1
	if resultado == ResultadoSaque.ACE:
		s["aces"] += 1
	elif resultado == ResultadoSaque.ERRO:
		s["erros"] += 1


## Nota do passe: "A" (perfeito), "B" (jogável), "C" (ruim) ou "ERRO" (ace sofrido).
func registrar_recepcao(id_jogador: int, qualidade: String) -> void:
	if qualidade in QUALIDADES_RECEPCAO:
		_de(id_jogador)["recepcoes"][qualidade] += 1
	if qualidade in QUALIDADES_RECEPCAO or qualidade == RECEPCAO_ERRO:
		_bruto(id_jogador)["recepcao"][qualidade] += 1


## falta = condução ou dois toques marcados no levantamento.
func registrar_levantamento(id_jogador: int, destino: DestinoLevantamento, virou_ataque: bool,
		falta := false) -> void:
	var l: Dictionary = _bruto(id_jogador)["levantamento"]
	l["tentativas"] += 1
	l["destinos"][NOMES_DESTINO[destino]] += 1
	if virou_ataque:
		l["viraram_ataque"] += 1
	if falta:
		l["faltas"] += 1


func registrar_ataque(id_jogador: int, resultado: ResultadoAtaque, largada := false) -> void:
	var a: Dictionary = _bruto(id_jogador)["ataque"]
	a["tentativas"] += 1
	if largada:
		a["largadas"] += 1
	match resultado:
		ResultadoAtaque.PONTO: a["pontos"] += 1
		ResultadoAtaque.ERRO_FORA: a["fora"] += 1
		ResultadoAtaque.ERRO_REDE: a["rede"] += 1
		ResultadoAtaque.BLOQUEADO: a["bloqueado"] += 1


func registrar_bloqueio(id_jogador: int, resultado: ResultadoBloqueio) -> void:
	var b: Dictionary = _bruto(id_jogador)["bloqueio"]
	match resultado:
		ResultadoBloqueio.PONTO: b["pontos"] += 1
		ResultadoBloqueio.AMORTECIDO: b["amortecidos"] += 1
		ResultadoBloqueio.EXPLORADO: b["explorados"] += 1
		ResultadoBloqueio.ERRO_REDE: b["rede"] += 1
		ResultadoBloqueio.ERRO_INVASAO: b["invasao"] += 1


func registrar_defesa(id_jogador: int, sucesso: bool, peixinho := false) -> void:
	var d: Dictionary = _bruto(id_jogador)["defesa"]
	d["tentadas"] += 1
	if sucesso:
		d["sucesso"] += 1
	if peixinho:
		d["peixinhos"] += 1


## erro_ms: negativo = saltou cedo, positivo = saltou atrasado.
func registrar_timing(id_jogador: int, tipo: TipoTiming, erro_ms: float) -> void:
	_bruto(id_jogador)["timing"][NOMES_TIMING[tipo]].append(erro_ms)


## Qualidade do contato de 0 a 1 (a mesma do Contato); vira perfeito/bom/regular/ruim.
func registrar_qualidade_contato(id_jogador: int, qualidade: float) -> void:
	_bruto(id_jogador)["contatos"][nivel_contato(qualidade)] += 1


## erro_m: distância (m) entre onde o jogador estava e a posição ideal naquele momento.
func registrar_posicionamento(id_jogador: int, momento: MomentoPosicao, erro_m: float) -> void:
	_bruto(id_jogador)["posicionamento"][NOMES_MOMENTO[momento]].append(erro_m)


## Leitura da direção do ataque adversário; sinal = o que denunciava a direção
## (ex.: "ombro aberto", "corpo virado para a paralela").
func registrar_leitura(id_jogador: int, acertou: bool, sinal := "") -> void:
	var l: Dictionary = _bruto(id_jogador)["leitura"]
	l["total"] += 1
	if acertou:
		l["acertos"] += 1
	if sinal != "":
		if not l["por_sinal"].has(sinal):
			l["por_sinal"][sinal] = {"acertos": 0, "total": 0}
		l["por_sinal"][sinal]["total"] += 1
		if acertou:
			l["por_sinal"][sinal]["acertos"] += 1


func nivel_contato(qualidade: float) -> String:
	if qualidade > config.contato_perfeito:
		return "perfeito"
	if qualidade > config.contato_bom:
		return "bom"
	if qualidade > config.contato_regular:
		return "regular"
	return "ruim"


# ---------------- Contadores antigos (compatibilidade) ----------------

func registrar_toque(id_jogador: int, tipo: int) -> void:
	var toques: Dictionary = _de(id_jogador)["toques"]
	toques[tipo] = toques.get(tipo, 0) + 1


func registrar_ponto_ataque(id_jogador: int) -> void:
	_somar(id_jogador, "pontos_ataque")


func registrar_erro(id_jogador: int) -> void:
	_somar(id_jogador, "erros")


func registrar_ace(id_jogador: int) -> void:
	_somar(id_jogador, "aces")


func registrar_ponto_bloqueio(id_jogador: int) -> void:
	_somar(id_jogador, "pontos_bloqueio")


## {id_jogador: {toques: {tipo: n}, pontos_ataque, erros, aces, pontos_bloqueio, recepcoes: {A, B, C}}}
func resumo() -> Dictionary:
	return _jogadores.duplicate(true)


# ---------------- Resumos calculados ----------------

## Tudo de um jogador, já com os índices calculados (ver _calcular) e os contadores antigos.
func resumo_jogador(id_jogador: int) -> Dictionary:
	var r := _calcular(_bruto(id_jogador).duplicate(true))
	r["id"] = id_jogador
	r.merge(_de(id_jogador).duplicate(true))
	return r


## Soma dos jogadores informados (ex.: os 4 do seu time) com os índices recalculados.
func resumo_time(ids: Array) -> Dictionary:
	var soma := _bruto_vazio()
	for id in ids:
		if _brutos.has(id):
			Metricas.somar_em(soma, _brutos[id])
	return _calcular(soma)


## Fundamento mais fraco do jogador com texto e treino sugerido (ver DiagnosticoEstatisticas).
func ponto_mais_fraco(id_jogador: int) -> Dictionary:
	return DiagnosticoEstatisticas.ponto_mais_fraco(resumo_jogador(id_jogador), config)


func _calcular(b: Dictionary) -> Dictionary:
	return {
		"saque": _calc_saque(b["saque"]),
		"recepcao": _calc_recepcao(b["recepcao"]),
		"levantamento": _calc_levantamento(b["levantamento"]),
		"ataque": _calc_ataque(b["ataque"]),
		"bloqueio": _calc_bloqueio(b["bloqueio"]),
		"defesa": _calc_defesa(b["defesa"]),
		"timing": _calc_timing(b["timing"]),
		"contatos": b["contatos"],
		"posicionamento": _calc_posicionamento(b["posicionamento"]),
		"leitura": _calc_leitura(b["leitura"]),
	}


func _calc_saque(s: Dictionary) -> Dictionary:
	var r := s.duplicate()
	r["eficiencia"] = Metricas.eficiencia(s["aces"], s["erros"], s["tentativas"])
	r["taxa_erro"] = Metricas.razao(s["erros"], s["tentativas"])
	return r


func _calc_recepcao(rec: Dictionary) -> Dictionary:
	var r := rec.duplicate()
	var total := 0
	var pontos := 0.0
	for nota in config.peso_recepcao:
		total += rec[nota]
		pontos += rec[nota] * float(config.peso_recepcao[nota])
	r["total"] = total
	r["media"] = Metricas.razao(pontos, total)
	r["perfeita"] = Metricas.razao(rec["A"], total)
	return r


func _calc_levantamento(l: Dictionary) -> Dictionary:
	var r := l.duplicate(true)
	r["virou_ataque"] = Metricas.razao(l["viraram_ataque"], l["tentativas"])
	return r


func _calc_ataque(a: Dictionary) -> Dictionary:
	var r := a.duplicate()
	var erros: int = a["fora"] + a["rede"] + a["bloqueado"]
	r["erros"] = erros
	r["aproveitamento"] = Metricas.razao(a["pontos"], a["tentativas"])
	r["eficiencia"] = Metricas.eficiencia(a["pontos"], erros, a["tentativas"])
	return r


func _calc_bloqueio(b: Dictionary) -> Dictionary:
	var r := b.duplicate()
	r["erros"] = b["rede"] + b["invasao"]
	r["toques"] = b["pontos"] + b["amortecidos"] + b["explorados"]
	return r


func _calc_defesa(d: Dictionary) -> Dictionary:
	var r := d.duplicate()
	r["aproveitamento"] = Metricas.razao(d["sucesso"], d["tentadas"])
	return r


func _calc_timing(t: Dictionary) -> Dictionary:
	var r := {}
	var todos: Array = []
	for nome in NOMES_TIMING:
		r[nome] = _estatistica_amostras(t[nome], "ms")
		todos.append_array(t[nome])
	r["geral"] = _estatistica_amostras(todos, "ms")
	return r


func _calc_posicionamento(p: Dictionary) -> Dictionary:
	var r := {}
	var todos: Array = []
	for nome in NOMES_MOMENTO:
		r[nome] = _estatistica_amostras(p[nome], "m")
		todos.append_array(p[nome])
	r["geral"] = _estatistica_amostras(todos, "m")
	return r


func _calc_leitura(l: Dictionary) -> Dictionary:
	var r := l.duplicate(true)
	r["aproveitamento"] = Metricas.razao(l["acertos"], l["total"])
	return r


## {n, media_<u>, desvio_<u>} de uma lista de amostras (u = unidade: "ms" ou "m").
func _estatistica_amostras(valores: Array, unidade: String) -> Dictionary:
	return {
		"n": valores.size(),
		"media_" + unidade: Metricas.media(valores),
		"desvio_" + unidade: Metricas.desvio(valores),
	}


func _bruto(id_jogador: int) -> Dictionary:
	if not _brutos.has(id_jogador):
		_brutos[id_jogador] = _bruto_vazio()
	return _brutos[id_jogador]


func _bruto_vazio() -> Dictionary:
	var destinos := {}
	for nome in NOMES_DESTINO:
		destinos[nome] = 0
	var contatos := {}
	for nome in NIVEIS_CONTATO:
		contatos[nome] = 0
	return {
		"saque": {"tentativas": 0, "aces": 0, "erros": 0},
		"recepcao": {"A": 0, "B": 0, "C": 0, RECEPCAO_ERRO: 0},
		"levantamento": {"tentativas": 0, "viraram_ataque": 0, "faltas": 0, "destinos": destinos},
		"ataque": {"tentativas": 0, "pontos": 0, "fora": 0, "rede": 0, "bloqueado": 0, "largadas": 0},
		"bloqueio": {"pontos": 0, "amortecidos": 0, "explorados": 0, "rede": 0, "invasao": 0},
		"defesa": {"tentadas": 0, "sucesso": 0, "peixinhos": 0},
		"timing": {"ataque": [], "bloqueio": []},
		"contatos": contatos,
		"posicionamento": {"recepcao": [], "defesa": [], "cobertura": []},
		"leitura": {"acertos": 0, "total": 0, "por_sinal": {}},
	}


func _somar(id_jogador: int, chave: String) -> void:
	_de(id_jogador)[chave] += 1


func _de(id_jogador: int) -> Dictionary:
	if not _jogadores.has(id_jogador):
		_jogadores[id_jogador] = {
			"toques": {}, "pontos_ataque": 0, "erros": 0, "aces": 0, "pontos_bloqueio": 0,
			"recepcoes": {"A": 0, "B": 0, "C": 0},
		}
	return _jogadores[id_jogador]
