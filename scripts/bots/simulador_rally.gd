## Simulador de rally sem gráficos (8 atletas, 8 cérebros, física e contato), no mesmo
## laço que o jogo deve usar: cérebros → atletas → bola → contatos → contexto → avisos.
## Serve de referência para o Modo4x4 e para os testes dos bots.
class_name SimuladorRally
extends RefCounted

const DT := 1.0 / 120.0

## Registro de um contato (para estatísticas/testes).
class Toque:
	var tempo := 0.0
	var atleta: Atleta
	var acao: Atleta.Acao
	var qualidade := 0.0
	var posicao := Vector3.ZERO
	var toque_do_lado := 0
	## Velocidade (m/s) da bola logo depois do contato.
	var velocidade := 0.0
	## Força pedida na batida (0,5–1; 1 = forte).
	var forca := 1.0

var quadra: ConfigQuadra
var contexto := ContextoJogo.new()
var fisica: FisicaBola
var contato: Contato
var formacao: Formacao4x4
var atletas: Array[Atleta] = []
## Um cérebro por atleta (null = humano).
var cerebros: Array[CerebroBot] = []
var res := Contato.Resultado.new()
var toques: Array[Toque] = []
## Picos de salto: [atleta, tempo]; saltos (decolagens): [atleta, tempo, carga, posição].
var picos: Array = []
var saltos: Array = []
var vel_max_horizontal := 0.0
var max_toques_seguidos := 0
var cruzou_rede_dentro := 0
## Passagens limpas pela rede: [tempo, sentido (-1 = foi para z<0)].
var cruzamentos: Array = []
var fim := false
var _vy_anterior := PackedFloat32Array()
var _estado_anterior := PackedInt32Array()
var _carga_anterior := PackedFloat32Array()
var _lancou_saque := false


## 'humano' = índice do atleta que fica sem cérebro, como o jogador humano parado (-1 = nenhum).
## 'cfg_humano' (opcional): em vez de ficar parado, o "humano" é controlado por um cérebro lento e
## impreciso (proxy de um jogador de verdade); os bots o enxergam como humano (ver CerebroBot.e_humano).
func _init(cfg_lado1: ConfigBot, cfg_lado2: ConfigBot, form: Formacao4x4, semente := 1, humano := -1,
		cfg_humano: ConfigBot = null) -> void:
	quadra = load("res://data/quadra_oficial.tres")
	var cb: ConfigBola = load("res://data/bola_oficial.tres")
	var cc: ConfigContato = load("res://data/contato_padrao.tres")
	formacao = form
	fisica = FisicaBola.new(cb, quadra)
	contato = Contato.new(cc, cb, quadra, semente)
	contexto.quadra = quadra
	contexto.fisica = fisica
	var papeis := [ContextoJogo.Papel.LEVANTADOR, ContextoJogo.Papel.PONTA_ESQUERDA,
		ContextoJogo.Papel.PONTA_DIREITA, ContextoJogo.Papel.LIBERO]
	for i in 8:
		var lado := 1 if i < 4 else -1
		var cfg := cfg_lado1 if lado == 1 else cfg_lado2
		var a: Atleta = AtletaJogador.new() if i == humano else Atleta.new()
		a.config = ConfigAtleta.new()
		a.config.tecnica = cfg.tecnica
		a.lado = lado
		a.id_jogador = i
		if i == humano:
			a.pose.destro = a.config.destro  # fora da árvore: o _ready do AtletaJogador pede a câmera
		else:
			a._ready()
		contexto.papeis[i] = papeis[i % 4]
		a.teleportar(form.posicao(form.recepcao, papeis[i % 4], lado))
		a.yaw = 0.0 if lado == 1 else 180.0
		atletas.append(a)
		contexto.atletas.append(a)
	for i in 8:
		var cfg := cfg_lado1 if i < 4 else cfg_lado2
		if i == humano and cfg_humano != null:
			(atletas[i] as AtletaJogador).controlado_por_bot = true
			atletas[i].set_meta(CerebroBot.META_HUMANO_SIMULADO, true)
			cerebros.append(CerebroBot.new(atletas[i], contexto, cfg_humano, form, semente * 31 + i))
		else:
			cerebros.append(null if i == humano else CerebroBot.new(atletas[i], contexto, cfg, form, semente * 31 + i))
	_vy_anterior.resize(8)
	_estado_anterior.resize(8)
	_carga_anterior.resize(8)


## Alturas e impulsões variadas por papel, como no Modo4x4 (_config_bot_atleta).
func variar_atletas() -> void:
	for a in atletas:
		var c := a.config
		var r := RandomNumberGenerator.new()
		r.seed = 1000 + a.id_jogador
		match contexto.papel(a):
			ContextoJogo.Papel.LEVANTADOR: c.altura = r.randf_range(1.74, 1.86)
			ContextoJogo.Papel.LIBERO: c.altura = r.randf_range(1.66, 1.78)
			_: c.altura = r.randf_range(1.80, 1.94)
		c.impulsao = r.randf_range(0.45, 0.62)
		c.destro = r.randf() > 0.15
		a.pose.destro = c.destro


func liberar() -> void:
	for a in atletas:
		a.free()
	atletas.clear()


## Começa um rally com uma bola "de graça" lançada do lado 'de_lado' para o outro.
func lancar_bola_livre(origem: Vector3, alvo: Vector3, apice: float) -> void:
	_reiniciar(-1 if origem.z < 0.0 else 1)
	contexto.fase = ContextoJogo.Fase.BOLA_EM_JOGO
	fisica.lancar(origem, FisicaBola.resolver_por_altura(fisica.cfg, quadra, origem, alvo, apice))
	# Todos reagem à bola lançada como se fosse um contato do adversário.
	for c in cerebros:
		if c != null:
			c.notificar_contato(atletas[4] if origem.z < 0.0 else atletas[0], Atleta.Acao.MANCHETE, 0.5)


## Começa um rally com saque do atleta de índice 'i'.
func comecar_saque(i: int) -> void:
	_reiniciar(atletas[i].lado)
	contexto.sacador = atletas[i]
	contexto.fase = ContextoJogo.Fase.PREPARANDO_SAQUE
	fisica.lancar(Vector3(0, 0.12, 0), Vector3.ZERO)
	fisica.em_repouso = true


func autorizar_saque() -> void:
	contexto.fase = ContextoJogo.Fase.SAQUE
	_lancou_saque = false
	cerebros[contexto.sacador.id_jogador].notificar_saque_autorizado()


func _reiniciar(lado_sacador: int) -> void:
	contexto.lado_sacador = lado_sacador
	contexto.ultimo_toque = null
	contexto.toques_lado = 0
	contexto.chamada = null
	contexto.lado_posse = lado_sacador
	toques.clear()
	picos.clear()
	saltos.clear()
	fim = false
	cruzou_rede_dentro = 0
	cruzamentos.clear()


## Um passo de simulação. Devolve false quando o rally acabou (bola no chão).
func passo() -> bool:
	if fim:
		return false
	contexto.tempo += DT
	for c in cerebros:
		if c != null:
			c.atualizar(DT)
	for i in atletas.size():
		var a := atletas[i]
		var antes := a.posicao_fisica()
		a.passo(DT)
		var v := Vector2(a.posicao_fisica().x - antes.x, a.posicao_fisica().z - antes.z).length() / DT
		vel_max_horizontal = maxf(vel_max_horizontal, v)
		_registrar_salto(i, a)
	_checar_lancamento_saque()
	if contexto.fase == ContextoJogo.Fase.PREPARANDO_SAQUE or (contexto.fase == ContextoJogo.Fase.SAQUE and not _lancou_saque):
		return true
	fisica.passo(DT)
	if fisica.teve_evento(FisicaBola.Evento.CRUZOU_REDE) and fisica.cruzou_dentro:
		cruzou_rede_dentro += 1
		cruzamentos.append([contexto.tempo, fisica.sentido_cruzamento])
	for a in atletas:
		if a.acao == Atleta.Acao.NENHUMA or a.acao == Atleta.Acao.SAQUE_LANCAR:
			continue
		var alvo := cerebros[a.id_jogador].alvo_contato() if cerebros[a.id_jogador] != null else Vector3.ZERO
		contato.opcoes_ataque = cerebros[a.id_jogador].opcoes_ataque if cerebros[a.id_jogador] != null else null
		if contato.tentar(a, fisica, alvo, res):
			fisica.lancar(fisica.posicao, res.velocidade, res.giro)
			_registrar_toque(a)
			break
	if fisica.teve_evento(FisicaBola.Evento.TOCOU_CHAO) and contexto.fase == ContextoJogo.Fase.BOLA_EM_JOGO:
		fim = true
		contexto.fase = ContextoJogo.Fase.PONTO
	return not fim


## Força um bloqueio: o atleta 'bloqueador' devolve a bola com a velocidade 'vel' (como um
## contato de BLOQUEIO de verdade: conta toque, avisa os cérebros). Para testar a cobertura.
func simular_bloqueio(bloqueador: Atleta, vel: Vector3) -> void:
	fisica.lancar(fisica.posicao, vel)
	res.acao = Atleta.Acao.BLOQUEIO
	res.qualidade = 0.6
	_registrar_toque(bloqueador)


func _checar_lancamento_saque() -> void:
	var s := contexto.sacador
	if contexto.fase != ContextoJogo.Fase.SAQUE or s == null or _lancou_saque:
		return
	if s.acao == Atleta.Acao.SAQUE_LANCAR:
		contato.lancar_saque(s, fisica, cerebros[s.id_jogador].saque_em_salto)
		_lancou_saque = true


func _registrar_salto(i: int, a: Atleta) -> void:
	var vy := a.velocidade.y
	if a.estado == Atleta.Estado.AR:
		if _estado_anterior[i] != Atleta.Estado.AR:
			saltos.append([a, contexto.tempo, _carga_anterior[i], a.posicao_fisica()])
		if _vy_anterior[i] > 0.0 and vy <= 0.0:
			picos.append([a, contexto.tempo])
	_vy_anterior[i] = vy
	_estado_anterior[i] = a.estado
	_carga_anterior[i] = a.carga


func _registrar_toque(a: Atleta) -> void:
	var u := contexto.ultimo_toque
	if res.acao == Atleta.Acao.BLOQUEIO:
		contexto.toques_lado = 0
	elif u != null and u.lado == a.lado and contexto.tipo_ultimo_toque != Atleta.Acao.BLOQUEIO:
		contexto.toques_lado += 1
	else:
		contexto.toques_lado = 1
	max_toques_seguidos = maxi(max_toques_seguidos, contexto.toques_lado)
	contexto.ultimo_toque = a
	contexto.tipo_ultimo_toque = res.acao
	contexto.qualidade_ultimo_toque = res.qualidade
	contexto.lado_posse = a.lado
	if res.acao == Atleta.Acao.SAQUE_BATER:
		contexto.fase = ContextoJogo.Fase.BOLA_EM_JOGO
	var r := fisica.prever_queda()
	contexto.previsao_ponto = r["ponto"]
	contexto.previsao_tempo = r["tempo"]
	var t := Toque.new()
	t.tempo = contexto.tempo
	t.atleta = a
	t.acao = res.acao
	t.qualidade = res.qualidade
	t.posicao = fisica.posicao
	t.toque_do_lado = contexto.toques_lado
	t.velocidade = fisica.velocidade.length()
	t.forca = res.forca
	toques.append(t)
	for c in cerebros:
		if c != null:
			c.notificar_contato(a, res.acao, res.qualidade)


## Roda até a bola cair ou até 'max_tempo' s.
func rodar(max_tempo := 12.0) -> void:
	var n := int(max_tempo / DT)
	for _i in n:
		if not passo():
			return
