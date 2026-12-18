## Árbitro: decide cada rally (lógica pura, sem nós, testável).
## Uso: iniciar_rally() → registrar_toque() a cada contato → processar_bola() depois de cada
## passo da física → atualizar() a cada quadro (tempo de saque). Ao marcar ponto emite `ponto`
## e ignora tudo até o próximo iniciar_rally().
##
## Lados: LADO_A = 1 (z > 0, time do jogador humano), LADO_B = -1 (z < 0).
## "Posse" = time que tem direito de jogar a bola agora (onde a bola está ou quem tocou por último).
class_name Arbitro
extends RefCounted

signal ponto(lado_vencedor: int, motivo: int, descricao: String)
signal toque_registrado(lado: int, contagem: int)

const LADO_A := 1
const LADO_B := -1
const NENHUM := 0

enum Motivo {
	BOLA_NO_CHAO_DENTRO,
	BOLA_FORA,
	NAO_PASSOU_REDE,
	FORA_DAS_ANTENAS,
	POR_BAIXO_DA_REDE,
	ANTENA,
	QUATRO_TOQUES,
	DOIS_TOQUES,
	CONDUCAO,
	TOQUE_NA_REDE,
	INVASAO,
	TEMPO_DE_SAQUE,
	SAQUE_ERRADO,
	SAQUE_NA_REDE,
	BLOQUEIO_DE_SAQUE,
}

enum Tipo { SAQUE, MANCHETE, TOQUE, ATAQUE, BLOQUEIO, DEFESA, PEIXINHO, OUTRO }

const TEXTO_MOTIVO := {
	Motivo.BOLA_NO_CHAO_DENTRO: "Bola no chão",
	Motivo.BOLA_FORA: "Bola fora",
	Motivo.NAO_PASSOU_REDE: "Bola não passou a rede",
	Motivo.FORA_DAS_ANTENAS: "Bola passou por fora da antena",
	Motivo.POR_BAIXO_DA_REDE: "Bola passou por baixo da rede",
	Motivo.ANTENA: "Bola tocou a antena",
	Motivo.QUATRO_TOQUES: "Quatro toques",
	Motivo.DOIS_TOQUES: "Dois toques",
	Motivo.CONDUCAO: "Condução",
	Motivo.TOQUE_NA_REDE: "Toque na rede",
	Motivo.INVASAO: "Invasão",
	Motivo.TEMPO_DE_SAQUE: "Demorou para sacar",
	Motivo.SAQUE_ERRADO: "O time que sacou tocou a bola antes de ela passar",
	Motivo.SAQUE_NA_REDE: "Saque na rede",
	Motivo.BLOQUEIO_DE_SAQUE: "Bloqueio/ataque de saque",
}
const TEXTO_REDE_NAO_PASSOU := "Bola bateu na rede e não passou"

var cfg: ConfigRegras
var quadra: ConfigQuadra

var rally_ativo := false
var lado_sacador := LADO_A
## Esperando o saque (conta o tempo de saque).
var aguardando_saque := false
## Time com direito de jogar a bola agora.
var lado_posse := NENHUM
## Toques do time com a posse (o bloqueio não entra, se a regra disser).
var toques := 0
## Último contato (responsável por bola fora/antena/rede).
var ultimo_lado := NENHUM
var ultimo_jogador := -1
var ultimo_tipo := Tipo.OUTRO
var ultimo_tempo := 0.0
## Último resultado: {vencedor, motivo, descricao}.
var ultimo_resultado := {}

var _tempo_inicio := 0.0
var _saque_em_voo := false
var _saque_tocou_rede := false
var _rede_desde_ultimo_toque := false
## Lado (pelo sinal de z) onde a bola estava no último processar_bola().
var _lado_bola := NENHUM
## Jogador do contato anterior DENTRO da posse atual (para dois toques); -1 se nenhum.
var _jogador_anterior := -1
## Toques e último jogador do time que mandou a bola para o outro lado, guardados quando ela
## cruza: se ela voltar sem ninguém do outro time tocar (ex.: rolou pela fita e voltou),
## a contagem continua de onde parou em vez de zerar.
var _toques_ao_cruzar := 0
var _jogador_ao_cruzar := -1


func _init(config_regras: ConfigRegras, config_quadra: ConfigQuadra) -> void:
	cfg = config_regras
	quadra = config_quadra


static func outro_lado(lado: int) -> int:
	return -lado


static func lado_do_z(z: float) -> int:
	if z > 0.0:
		return LADO_A
	if z < 0.0:
		return LADO_B
	return NENHUM


func nome_lado(lado: int) -> String:
	return cfg.nome_time_a if lado == LADO_A else cfg.nome_time_b


# ---------------------------------------------------------------- Rally

func iniciar_rally(sacador: int, tempo := 0.0) -> void:
	rally_ativo = true
	aguardando_saque = true
	lado_sacador = sacador
	lado_posse = sacador
	toques = 0
	ultimo_lado = NENHUM
	ultimo_jogador = -1
	ultimo_tipo = Tipo.OUTRO
	ultimo_resultado = {}
	_tempo_inicio = tempo
	_saque_em_voo = false
	_saque_tocou_rede = false
	_rede_desde_ultimo_toque = false
	_lado_bola = sacador
	_jogador_anterior = -1
	_toques_ao_cruzar = 0
	_jogador_ao_cruzar = -1


## Tempo de saque: chame a cada quadro com o relógio do jogo.
func atualizar(tempo: float) -> void:
	if not rally_ativo or not aguardando_saque or cfg.saque_tempo_limite_s <= 0.0:
		return
	if tempo - _tempo_inicio > cfg.saque_tempo_limite_s:
		_falta(lado_sacador, Motivo.TEMPO_DE_SAQUE)


# ---------------------------------------------------------------- Toques

## Um contato de jogador com a bola. `duracao_contato` (s) serve para detectar condução.
func registrar_toque(id_jogador: int, lado: int, tipo: int, tempo: float,
		duracao_contato := 0.0) -> void:
	if not rally_ativo:
		return
	if aguardando_saque:
		_registrar_saque(id_jogador, lado, tempo)
		return
	if _saque_em_voo and lado == lado_sacador:
		_falta(lado, Motivo.SAQUE_ERRADO)
		return
	if _e_bloqueio_ou_ataque_de_saque(lado, tipo):
		_falta(lado, Motivo.BLOQUEIO_DE_SAQUE)
		return
	if cfg.detectar_conducao and duracao_contato > cfg.tolerancia_conducao_s:
		_falta(lado, Motivo.CONDUCAO)
		return
	if lado != lado_posse:
		_mudar_posse(lado)
	elif _contato_simultaneo(id_jogador, tempo):
		return # mesmo contato (ou primeiro toque numa ação única): não conta de novo
	elif _e_dois_toques(id_jogador, tipo):
		_falta(lado, Motivo.DOIS_TOQUES)
		return
	_contar_toque(id_jogador, lado, tipo, tempo)


func _registrar_saque(id_jogador: int, lado: int, tempo: float) -> void:
	if lado != lado_sacador:
		return # só o time que saca pode pôr a bola em jogo
	aguardando_saque = false
	_saque_em_voo = true
	_contar_toque(id_jogador, lado, Tipo.SAQUE, tempo)


func _e_bloqueio_ou_ataque_de_saque(lado: int, tipo: int) -> bool:
	return cfg.bloqueio_ataque_de_saque_e_falta and ultimo_tipo == Tipo.SAQUE \
		and lado != lado_sacador and (tipo == Tipo.BLOQUEIO or tipo == Tipo.ATAQUE)


## Mesmo jogador de novo dentro da janela de contato simultâneo, ou (exceção FIVB) no
## primeiro toque do time dentro de uma única ação.
func _contato_simultaneo(id_jogador: int, tempo: float) -> bool:
	if not cfg.detectar_dois_toques or id_jogador != _jogador_anterior:
		return false
	var dt := tempo - ultimo_tempo
	if dt <= cfg.tolerancia_dois_toques_s:
		return true
	return cfg.permite_dois_toques_no_primeiro and toques == 1 \
		and ultimo_tipo != Tipo.BLOQUEIO and dt <= cfg.janela_acao_unica_s


## Mesmo jogador tocando duas vezes seguidas. Depois do próprio bloqueio é permitido.
func _e_dois_toques(id_jogador: int, _tipo: int) -> bool:
	return cfg.detectar_dois_toques and id_jogador == _jogador_anterior \
		and ultimo_tipo != Tipo.BLOQUEIO


func _contar_toque(id_jogador: int, lado: int, tipo: int, tempo: float) -> void:
	if not (tipo == Tipo.BLOQUEIO and not cfg.bloqueio_conta_toque):
		toques += 1
	ultimo_lado = lado
	ultimo_jogador = id_jogador
	ultimo_tipo = tipo
	ultimo_tempo = tempo
	_jogador_anterior = id_jogador
	_rede_desde_ultimo_toque = false
	if toques > cfg.max_toques:
		_falta(lado, Motivo.QUATRO_TOQUES)
		return
	toque_registrado.emit(lado, toques)


func _mudar_posse(lado: int) -> void:
	if lado == lado_posse:
		return
	lado_posse = lado
	toques = 0
	_jogador_anterior = -1


# ---------------------------------------------------------------- Corpo do jogador

## Jogador encostou na faixa da rede entre as antenas durante a jogada.
func registrar_toque_rede(lado: int) -> void:
	if rally_ativo and not aguardando_saque and cfg.toque_na_rede_e_falta:
		_falta(lado, Motivo.TOQUE_NA_REDE)


## Pé além da linha central. `distancia_alem_da_linha` = quanto o pé INTEIRO passou da linha (m);
## sem o valor, o jogo já decidiu que invadiu. Devolve true se marcou falta.
func registrar_invasao(lado: int, distancia_alem_da_linha := INF) -> bool:
	if not rally_ativo or aguardando_saque or not cfg.invasao_e_falta:
		return false
	if distancia_alem_da_linha <= cfg.margem_invasao_m:
		return false
	_falta(lado, Motivo.INVASAO)
	return true


# ---------------------------------------------------------------- Bola

## Lê os eventos do último passo (ou avancar()) da física.
func processar_bola(fisica: FisicaBola, _tempo := 0.0) -> void:
	if not rally_ativo or aguardando_saque:
		return
	if fisica.teve_evento(FisicaBola.Evento.TOCOU_REDE) and _bola_na_rede(fisica):
		return
	if fisica.teve_evento(FisicaBola.Evento.TOCOU_ANTENA):
		_falta(ultimo_lado, Motivo.ANTENA)
		return
	if fisica.teve_evento(FisicaBola.Evento.TOCOU_POSTE):
		_falta(ultimo_lado, Motivo.BOLA_FORA)
		return
	if _verificar_cruzamento(fisica):
		return
	if fisica.teve_evento(FisicaBola.Evento.TOCOU_CHAO):
		_bola_no_chao(fisica.ponto_chao)


## Rede tocada pela bola. Fora das antenas = bola fora. Devolve true se marcou ponto.
func _bola_na_rede(fisica: FisicaBola) -> bool:
	_rede_desde_ultimo_toque = true
	if absf(fisica.ponto_rede.x) > quadra.meia_largura():
		_falta(ultimo_lado, Motivo.BOLA_FORA)
		return true
	if _saque_em_voo:
		_saque_tocou_rede = true
	return false


## Trata a passagem da bola pelo plano da rede. Também pega a bola que passa "rolando" pela fita
## (a física não marca CRUZOU_REDE no passo em que toca a rede). Devolve true se marcou ponto.
func _verificar_cruzamento(fisica: FisicaBola) -> bool:
	var lado_agora := lado_do_z(fisica.posicao.z)
	var cruzou := fisica.teve_evento(FisicaBola.Evento.CRUZOU_REDE)
	var destino := NENHUM
	var dentro := true
	var ponto_passagem := fisica.ponto_cruzamento
	if cruzou:
		destino = LADO_A if fisica.sentido_cruzamento > 0 else LADO_B
		dentro = fisica.cruzou_dentro
	elif lado_agora != NENHUM and _lado_bola != NENHUM and lado_agora != _lado_bola:
		destino = lado_agora # passou por cima da fita
		ponto_passagem = fisica.posicao
		dentro = absf(fisica.posicao.x) <= quadra.meia_largura()
	if lado_agora != NENHUM:
		_lado_bola = lado_agora
	if destino == NENHUM:
		return false
	return _bola_passou(destino, dentro, ponto_passagem)


func _bola_passou(destino: int, dentro: bool, ponto_passagem: Vector3) -> bool:
	var indo_ao_adversario := ultimo_lado != destino
	if indo_ao_adversario and not dentro:
		var por_baixo := ponto_passagem.y < quadra.altura_rede \
			and absf(ponto_passagem.x) <= quadra.meia_largura()
		_falta(ultimo_lado, Motivo.POR_BAIXO_DA_REDE if por_baixo else Motivo.FORA_DAS_ANTENAS)
		return true
	if _saque_em_voo and indo_ao_adversario:
		_saque_em_voo = false
		if _saque_tocou_rede and not cfg.saque_na_rede_vale:
			_falta(lado_sacador, Motivo.SAQUE_NA_REDE)
			return true
	if indo_ao_adversario:
		_toques_ao_cruzar = toques
		_jogador_ao_cruzar = _jogador_anterior
		_mudar_posse(destino)
	elif lado_posse != destino:
		_bola_voltou(destino)
	return false


## A bola voltou para o lado de quem tocou por último sem o outro time encostar nela:
## a posse volta com a mesma contagem de toques (não ganha 3 toques novos). Se foi o saque,
## ele continua "em voo" (o próprio time não pode tocar e, se cair ali, não passou a rede).
func _bola_voltou(destino: int) -> void:
	lado_posse = destino
	toques = _toques_ao_cruzar
	_jogador_anterior = _jogador_ao_cruzar
	if ultimo_tipo == Tipo.SAQUE and destino == lado_sacador:
		_saque_em_voo = true


func _bola_no_chao(ponto_chao: Vector3) -> void:
	var lado_chao := lado_do_z(ponto_chao.z)
	if lado_chao == NENHUM:
		lado_chao = lado_posse
	if _saque_em_voo and lado_chao == lado_sacador:
		_falta(lado_sacador, Motivo.NAO_PASSOU_REDE)
		return
	if not quadra.ponto_dentro(ponto_chao, cfg.raio_marca_bola_m):
		_falta(ultimo_lado, Motivo.BOLA_FORA)
		return
	var texto := TEXTO_REDE_NAO_PASSOU \
		if lado_chao == ultimo_lado and _rede_desde_ultimo_toque else ""
	_falta(lado_chao, Motivo.BOLA_NO_CHAO_DENTRO, texto)


# ---------------------------------------------------------------- Ponto

func _falta(lado_infrator: int, motivo: int, texto := "") -> void:
	if lado_infrator == NENHUM:
		lado_infrator = lado_posse
	_marcar_ponto(outro_lado(lado_infrator), motivo, texto)


func _marcar_ponto(vencedor: int, motivo: int, texto := "") -> void:
	if not rally_ativo:
		return
	rally_ativo = false
	aguardando_saque = false
	if texto.is_empty():
		texto = TEXTO_MOTIVO[motivo]
	var descricao := "%s — ponto do %s" % [texto, nome_lado(vencedor)]
	ultimo_resultado = {"vencedor": vencedor, "motivo": motivo, "descricao": descricao}
	ponto.emit(vencedor, motivo, descricao)
