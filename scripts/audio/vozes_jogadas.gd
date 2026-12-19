## Vozes dos jogadores (frases gravadas na ElevenLabs, em assets/vozes/<frase>_<voz>.ogg).
## Ouve os sinais do Modo4x4 e decide quem grita o quê: "Minha!" na chamada, "Finta!",
## "Bloqueio duplo!", "De graça!", "Fora!", "Cobre!", reações no ponto etc.
## Cada atleta tem uma voz (e um tom próprio); há intervalos mínimos para ninguém falar demais.
class_name VozesJogadas
extends RefCounted

## Uma fala aconteceu (o FeedbackJogo mostra o balão com o texto).
signal falou(atleta: Atleta, texto: String)

const PASTA := "res://assets/vozes/"
const FRASES: Array[StringName] = [&"minha", &"deixa", &"bola", &"de_graca", &"finta",
	&"bloqueio_duplo", &"pega", &"desgracado", &"vai", &"explora", &"fora", &"boa", &"cobre",
	&"aqui", &"segura", &"vamo", &"que_isso", &"ta_dentro"]
const TEXTO := {&"minha": "MINHA!", &"deixa": "DEIXA!", &"bola": "BOLA!", &"de_graca": "DE GRAÇA!",
	&"finta": "FINTA!", &"bloqueio_duplo": "BLOQUEIO DUPLO!", &"pega": "PEGA!",
	&"desgracado": "DESGRAÇADO!", &"vai": "VAI!", &"explora": "EXPLORA A MÃO!", &"fora": "FORA!",
	&"boa": "BOA!", &"cobre": "COBRE!", &"aqui": "AQUI!", &"segura": "SEGURA!", &"vamo": "VAMO!",
	&"que_isso": "QUE ISSO!", &"ta_dentro": "TÁ DENTRO!"}
## Voz de cada papel (levantador, ponta esq., ponta dir., líbero) e tom por atleta.
const VOZ_POR_PAPEL := ["m1", "m2", "m1", "f1"]
const TONS := [1.0, 0.96, 1.06, 1.02, 0.93, 1.04, 0.98, 1.08]
## Intervalos mínimos (s de jogo): por atleta e entre duas falas quaisquer.
const INTERVALO_ATLETA := 2.5
const INTERVALO_GERAL := 1.2
## Altura da boca (fração da altura do atleta).
const ALTURA_BOCA := 0.93
## Intensidade das falas (0–1) no SomJogo.
const INTENSIDADE := 0.95

# Quando falar (chances 0–1 e limites).
## "Minha!" dos bots só na bola que vem do adversário (saque/ataque), e nem sempre.
const CHANCE_MINHA := 0.5
const CHANCE_DEIXA := 0.2
const ATRASO_DEIXA := 0.35
const CHANCE_FINTA := 0.7
const CHANCE_BLOQUEIO_DUPLO := 0.35
const DIST_REDE_BLOQUEIO_M := 1.4
const CHANCE_DE_GRACA := 0.6
## Bola indo para o outro lado mais rápido que isto (m/s) depois de manchete/toque = bola de graça.
const VEL_BOLA_DE_GRACA := 4.5
const CHANCE_FORA := 0.6
const MARGEM_FORA_M := 0.35
const ALTURA_MAX_FORA_M := 4.0
const CHANCE_COBRE := 0.5
const CHANCE_QUE_ISSO_CORPO := 0.3
const CHANCE_LEVANTADOR := 0.15
const QUALIDADE_RECEPCAO_OTIMA := 0.85
const CHANCE_RECEPCAO := 0.2
const CHANCE_PONTO := 0.45
const CHANCE_LAMENTO := 0.2
const MARGEM_LINHA_M := 0.25

var modo: Modo4x4
var som: SomJogo
var rng := RandomNumberGenerator.new()
## Para os testes: falas na ordem em que aconteceram ([atleta, frase]).
var historico: Array = []

var _streams := {}  # "frase_voz" -> AudioStream
var _ultima_fala := {}  # Atleta -> tempo
var _t_geral := -INF
var _fila: Array = []  # [tempo, frase, atleta]
var _chamada_anterior: Atleta
var _fora_avisado := false


func _init(m: Modo4x4, s: SomJogo) -> void:
	modo = m
	som = s
	rng.randomize()
	for f in FRASES:
		for v in ["m1", "m2", "f1"]:
			var caminho := "%s%s_%s.ogg" % [PASTA, f, v]
			if ResourceLoader.exists(caminho):
				_streams["%s_%s" % [f, v]] = load(caminho)
	modo.contato_feito.connect(_ao_contato)
	modo.jogada_especial.connect(_ao_jogada)
	modo.ponto_marcado.connect(_ao_ponto)


func quantidade_frases() -> int:
	return _streams.size()


func voz_de(a: Atleta) -> String:
	return VOZ_POR_PAPEL[modo.contexto.papel(a) % VOZ_POR_PAPEL.size()]


## Fala agora (se o atleta e o jogo não falaram há pouco). Devolve true se falou.
func falar(frase: StringName, a: Atleta, forcar := false) -> bool:
	if a == null:
		return false
	var t := modo.contexto.tempo
	if not forcar and (t - _t_geral < INTERVALO_GERAL or t - _ultima_fala.get(a, -INF) < INTERVALO_ATLETA):
		return false
	var s: AudioStream = _streams.get("%s_%s" % [frase, voz_de(a)])
	_t_geral = t
	_ultima_fala[a] = t
	historico.append([a, frase])
	if s != null and som != null and som.is_inside_tree():
		var boca := a.posicao_fisica() + Vector3(0.0, a.config.altura * ALTURA_BOCA, 0.0)
		som.tocar_stream(s, boca, INTENSIDADE, TONS[a.id_jogador % TONS.size()], SomJogo.VOZ)
	falou.emit(a, TEXTO.get(frase, String(frase).to_upper()))
	return true


## Fala daqui a `atraso` s de jogo.
func falar_depois(frase: StringName, a: Atleta, atraso: float) -> void:
	_fila.append([modo.contexto.tempo + atraso, frase, a])


## A cada passo da física: chamadas, "fora!" e falas atrasadas.
func atualizar() -> void:
	var c := modo.contexto
	for i in range(_fila.size() - 1, -1, -1):
		if c.tempo >= _fila[i][0]:
			var item: Array = _fila[i]
			_fila.remove_at(i)
			falar(item[1], item[2])
	var quem: Atleta = c.chamada
	if quem != null and quem != _chamada_anterior:
		# O "Minha!" do jogador (botão) sempre sai; o dos bots só na bola que vem do outro lado.
		var bola_de_la := c.ultimo_toque != null and c.ultimo_toque.lado != quem.lado
		if quem == modo.jogador:
			falar(&"minha", quem, true)
		elif bola_de_la and rng.randf() < CHANCE_MINHA:
			if falar(&"minha", quem):
				var colega := _mais_perto(quem.lado, quem.posicao_fisica(), [quem, modo.jogador])
				if colega != null and rng.randf() < CHANCE_DEIXA:
					falar_depois(&"deixa", colega, ATRASO_DEIXA)
	_chamada_anterior = quem
	_verificar_fora()


## Bola do adversário vindo e caindo fora: quem está perto grita "FORA!" (uma vez por bola).
func _verificar_fora() -> void:
	var c := modo.contexto
	var b := modo.bola
	if _fora_avisado or c.fase != ContextoJogo.Fase.BOLA_EM_JOGO or b == null or not b.ativa \
			or c.ultimo_toque == null:
		return
	var p := c.previsao_ponto
	var lado := ContextoJogo.lado_do_ponto(p)
	if lado == c.ultimo_toque.lado or b.fisica.velocidade.y > 0.0 or b.fisica.posicao.y > ALTURA_MAX_FORA_M:
		return
	var q := modo.quadra
	if absf(p.x) < q.meia_largura() + MARGEM_FORA_M and absf(p.z) < q.meio_comprimento() + MARGEM_FORA_M:
		return
	_fora_avisado = true
	if rng.randf() < CHANCE_FORA:
		falar(&"fora", _mais_perto(lado, p, [modo.jogador]))


func _ao_contato(a: Atleta, acao: Atleta.Acao, qualidade: float) -> void:
	_fora_avisado = false
	var c := modo.contexto
	var v := modo.bola.fisica.velocidade
	match acao:
		Atleta.Acao.ATAQUE:
			var bloqueadores := 0
			for o in c.atletas_do_lado(-a.lado):
				if not o.no_chao() and absf(o.posicao_fisica().z) < DIST_REDE_BLOQUEIO_M:
					bloqueadores += 1
			if bloqueadores >= 2 and rng.randf() < CHANCE_BLOQUEIO_DUPLO:
				falar(&"bloqueio_duplo", _mais_perto(a.lado, a.posicao_fisica(), [a, modo.jogador]))
		Atleta.Acao.MANCHETE, Atleta.Acao.TOQUE:
			# Bola devolvida sem ataque: o outro time ganha uma "bola de graça".
			if v.z * a.lado < -VEL_BOLA_DE_GRACA and c.toques_lado >= 2:
				if rng.randf() < CHANCE_DE_GRACA:
					falar_depois(&"de_graca", _mais_perto(-a.lado, modo.bola.fisica.posicao, [modo.jogador]), 0.15)
			elif acao == Atleta.Acao.MANCHETE and c.toques_lado <= 1 and rng.randf() < CHANCE_RECEPCAO:
				# Só elogia a recepção perfeita (o "segura!" depois de uma ruim não fazia sentido).
				if qualidade > QUALIDADE_RECEPCAO_OTIMA:
					falar(&"boa", _mais_perto(a.lado, a.posicao_fisica(), [a, modo.jogador]))


func _ao_jogada(tipo: StringName, a: Atleta, posicao: Vector3) -> void:
	if a == null:
		return
	match tipo:
		&"finta":
			if rng.randf() < CHANCE_FINTA:
				falar(&"finta", _mais_perto(-a.lado, posicao, [modo.jogador]), true)
		&"bloqueio_toque":
			# O bloqueio amorteceu e a bola volta: o time que atacou pede cobertura.
			var atacante := modo.contexto.ultimo_toque
			if rng.randf() < CHANCE_COBRE:
				falar(&"cobre", _mais_perto(-a.lado, posicao, [modo.jogador, atacante]))
		&"bola_no_corpo":
			if a != modo.jogador and rng.randf() < CHANCE_QUE_ISSO_CORPO:
				falar(&"que_isso", a)
		&"levantamento":
			if a == modo.jogador or rng.randf() >= CHANCE_LEVANTADOR:
				return
			# O levantador só avisa o atacante ("Vai!") — sem "explora" aleatório.
			falar(&"vai", a)


func _ao_ponto(vencedor: int, motivo: int, _descricao: String, tipo_ultimo: int, lado_ultimo: int,
		ponto_chao: Vector3) -> void:
	_fila.clear()
	var q := modo.quadra
	var no_chao := motivo == Arbitro.Motivo.BOLA_NO_CHAO_DENTRO
	var na_linha := no_chao and (absf(absf(ponto_chao.x) - q.meia_largura()) < MARGEM_LINHA_M \
		or absf(absf(ponto_chao.z) - q.meio_comprimento()) < MARGEM_LINHA_M)
	var festa := _mais_perto(vencedor, ponto_chao, [modo.jogador])
	if rng.randf() < CHANCE_PONTO:
		var frase := &"ta_dentro" if na_linha else (&"vamo" if rng.randf() < 0.5 else &"boa")
		falar(frase, festa, true)
	# Quem perdeu: atacado no chão = "desgraçado!"; erro do próprio time = "que isso!".
	var triste := _mais_perto(-vencedor, ponto_chao, [modo.jogador])
	if triste == null or rng.randf() >= CHANCE_LAMENTO:
		return
	if no_chao and lado_ultimo == vencedor and tipo_ultimo == Atleta.Acao.ATAQUE:
		falar_depois(&"desgracado", triste, 0.5)
	elif lado_ultimo != vencedor:
		falar_depois(&"que_isso", triste, 0.5)


## Atleta do lado mais perto de `p`, sem os de `fora`.
func _mais_perto(lado: int, p: Vector3, fora: Array) -> Atleta:
	var melhor: Atleta = null
	var d_min := INF
	for o in modo.contexto.atletas_do_lado(lado):
		if o in fora:
			continue
		var d := Vector2(o.posicao_fisica().x - p.x, o.posicao_fisica().z - p.z).length()
		if d < d_min:
			d_min = d
			melhor = o
	return melhor
