## Liga os componentes de feedback visual aos acontecimentos da partida:
## placar, cartão do ponto, marca de queda, rastro, clarão/tremor no impacto, anel do tempo,
## anéis dos times e balões de fala dos bots.
class_name FeedbackJogo
extends Node

## Bola acima desta velocidade (m/s) depois do contato ganha rastro.
const VEL_RASTRO := 14.0
## Clarão só em contatos acima desta velocidade (m/s) da bola.
const VEL_CLARAO := 10.0
## Tremor da câmera só para contatos a até esta distância (m) do jogador.
const DIST_TREMOR := 5.0
## Anel do tempo: aparece quando faltam até tantos segundos; previsão recalculada a cada tanto (s).
const TEMPO_ANEL_MAX := 1.4
const INTERVALO_PREVISAO := 0.08
const PASSO_PREVISAO := 1.0 / 120.0
const TEMPO_PREVISAO_MAX := 3.0
## Bola a menos disto (m) de uma linha conta como "na linha".
const MARGEM_LINHA := 0.1
## Siglas dos papéis (ordem de ContextoJogo.Papel).
const SIGLAS := ["LEV", "PE", "PD", "LÍB"]
## Centro da quadra de quem marcou, como fração da meia quadra (0,5 = meio do lado).
const CENTRO_LADO := 0.5

var modo: Modo4x4
var jogador: AtletaJogador
var bola: Bola
var quadra: ConfigQuadra
var pipeline: PipelinePixel

var placar_hud: PlacarHud
var popup: PopupPonto
var efeitos: EfeitosJogada
var flash_tela: FlashTela
var _marca: MarcaQueda
var _rastro: RastroBola
var _ponto_bola := Node3D.new()
var _clarao: FlashImpacto
var _tremor := TremorCamera.new()
var _anel_tempo: AnelTempo
var _previsao: MarcaPrevisao
var _baloes := {}  # Atleta -> BalaoFala
var _sim: FisicaBola
var _t_previsao := 0.0
var _anel_total := 0.0
var _chamada_anterior: Atleta
var _ajudas := true


func configurar(m: Modo4x4, j: AtletaJogador, b: Bola, q: ConfigQuadra, p: PipelinePixel,
		mundo: Node, camada: CanvasLayer) -> void:
	modo = m
	jogador = j
	bola = b
	quadra = q
	pipeline = p
	placar_hud = PlacarHud.new()
	camada.add_child(placar_hud)
	flash_tela = FlashTela.new()
	camada.add_child(flash_tela)
	popup = PopupPonto.new()
	camada.add_child(popup)
	_marca = MarcaQueda.new()
	mundo.add_child(_marca)
	mundo.add_child(_ponto_bola)
	_rastro = RastroBola.new()
	mundo.add_child(_rastro)
	_rastro.seguir(_ponto_bola)
	_clarao = FlashImpacto.new()
	mundo.add_child(_clarao)
	_anel_tempo = AnelTempo.new()
	mundo.add_child(_anel_tempo)
	_previsao = MarcaPrevisao.new()
	mundo.add_child(_previsao)
	efeitos = EfeitosJogada.new()
	efeitos.tremor = _tremor
	efeitos.flash_tela = flash_tela
	mundo.add_child(efeitos)
	efeitos.seguir(_ponto_bola)
	_sim = FisicaBola.new(b.config_bola, q)
	for a in modo.contexto.atletas:
		if a == jogador:
			continue
		var anel := AnelTime.new()
		a.add_child(anel)
		var nosso := a.lado == jogador.lado
		anel.configurar(DesenhoChao.COR_OURO if nosso else DesenhoChao.COR_CORAL,
			SIGLAS[modo.contexto.papel(a)])
		if a.perfil != null:
			anel.configurar_humor(PerfilAtleta.nome_humor(a.perfil.humor), PerfilAtleta.cor_humor(a.perfil.humor))
		var balao := BalaoFala.new()
		a.add_child(balao)
		_baloes[a] = balao
	modo.contato_feito.connect(_ao_contato)
	if modo.vozes != null:
		modo.vozes.falou.connect(_ao_falar)
	modo.ponto_marcado.connect(_ao_ponto)
	modo.jogada_especial.connect(_ao_jogada)
	modo.placar_mudou.connect(func(_t): atualizar_placar())
	atualizar_placar()


# ---------------- Placar e ponto ----------------

func atualizar_placar() -> void:
	var p := modo.placar
	var nosso := jogador.lado
	var tag := ""
	var tag_nosso := true
	for lado in [nosso, -nosso]:
		if _tem_set_point(lado):
			var match_point: bool = p.sets_de(lado) == p.cfg.sets_para_vencer - 1
			tag = "MATCH POINT" if match_point else "SET POINT"
			tag_nosso = lado == nosso
	placar_hud.atualizar(p.pontos_de(nosso), p.pontos_de(-nosso), p.sets_de(nosso), p.sets_de(-nosso),
		tag, tag_nosso)


## O lado fecha o set se marcar o próximo ponto?
func _tem_set_point(lado: int) -> bool:
	var p := modo.placar
	if p.terminada:
		return false
	var meus := p.pontos_de(lado) + 1
	return meus >= p.pontos_para_fechar() and meus - p.pontos_de(-lado) >= p.cfg.diferenca_minima


func _ao_ponto(vencedor: int, motivo: int, descricao: String, tipo_ultimo: int, lado_ultimo: int,
		ponto_chao: Vector3) -> void:
	_rastro.desativar()
	_anel_tempo.esconder()
	var no_chao := motivo == Arbitro.Motivo.BOLA_NO_CHAO_DENTRO or motivo == Arbitro.Motivo.BOLA_FORA
	if no_chao:
		_marca.marcar(ponto_chao, motivo == Arbitro.Motivo.BOLA_NO_CHAO_DENTRO)
	var titulo := _titulo(motivo, tipo_ultimo, lado_ultimo == vencedor, ponto_chao)
	var p := modo.placar
	popup.mostrar(p.pontos_de(jogador.lado), p.pontos_de(-jogador.lado), vencedor == jogador.lado,
		titulo, descricao)
	_comemorar(vencedor)
	var nosso_ponto := vencedor == jogador.lado
	efeitos.ponto(Vector3(0.0, 0.0, vencedor * quadra.meio_comprimento() * CENTRO_LADO), nosso_ponto)
	if modo.som != null:
		modo.som.tocar_torcida_ponto(nosso_ponto)


## Título curto do lance (o detalhe completo vem do árbitro).
func _titulo(motivo: int, tipo_ultimo: int, ultimo_e_do_vencedor: bool, ponto_chao: Vector3) -> String:
	match motivo:
		Arbitro.Motivo.BOLA_NO_CHAO_DENTRO:
			if _na_linha(ponto_chao):
				return "NA LINHA!"
			if not ultimo_e_do_vencedor:
				return "NO CHÃO"
			match tipo_ultimo:
				Arbitro.Tipo.SAQUE: return "ACE!"
				Arbitro.Tipo.ATAQUE: return "CORTADA!"
				Arbitro.Tipo.BLOQUEIO: return "BLOQUEIO!"
			return "PONTO!"
		Arbitro.Motivo.BOLA_FORA, Arbitro.Motivo.FORA_DAS_ANTENAS:
			return "FORA"
		Arbitro.Motivo.ANTENA:
			return "ANTENA"
		Arbitro.Motivo.NAO_PASSOU_REDE, Arbitro.Motivo.POR_BAIXO_DA_REDE, Arbitro.Motivo.SAQUE_NA_REDE:
			return "REDE"
		Arbitro.Motivo.TOQUE_NA_REDE:
			return "TOQUE NA REDE"
		Arbitro.Motivo.INVASAO:
			return "INVASÃO"
		Arbitro.Motivo.QUATRO_TOQUES:
			return "4 TOQUES"
		Arbitro.Motivo.DOIS_TOQUES:
			return "DOIS TOQUES"
		Arbitro.Motivo.CONDUCAO:
			return "CONDUÇÃO"
	return "ERRO"


func _na_linha(p: Vector3) -> bool:
	var dx := absf(absf(p.x) - quadra.meia_largura())
	var dz := absf(absf(p.z) - quadra.meio_comprimento())
	return minf(dx, dz) < MARGEM_LINHA


## Balão com a frase que o jogador gritou (vozes da ElevenLabs).
func _ao_falar(a: Atleta, texto: String) -> void:
	if _baloes.has(a):
		_baloes[a].falar(texto)


## Um bot do time que marcou fala "BOA!" (sem vozes; com vozes o balão vem da fala).
func _comemorar(vencedor: int) -> void:
	if modo.vozes != null:
		return
	for a in modo.contexto.atletas_do_lado(vencedor):
		if _baloes.has(a):
			_baloes[a].falar("BOA!")
			return


# ---------------- Contato ----------------

func _ao_contato(a: Atleta, acao: Atleta.Acao, qualidade: float) -> void:
	_anel_tempo.esconder()
	var v := bola.fisica.velocidade.length()
	var cor := DesenhoChao.COR_OURO if a.lado == jogador.lado else DesenhoChao.COR_CORAL
	if v >= VEL_RASTRO:
		_rastro.ativar(cor)
	else:
		_rastro.desativar()
	var forte := acao == Atleta.Acao.ATAQUE or acao == Atleta.Acao.BLOQUEIO or acao == Atleta.Acao.SAQUE_BATER
	if forte and v >= VEL_CLARAO and Sessao.efeitos_visuais:
		_clarao.disparar(bola.fisica.posicao, clampf(qualidade, 0.3, 1.0))
	# Cortada que não é forte nem finta ganha o tapa "fraco" (variação por força do golpe).
	if acao == Atleta.Acao.ATAQUE and v < Modo4x4.VEL_CORTADA_FORTE_MS and modo.som != null \
			and not (modo.ultimo_res != null and modo.ultimo_res.finta):
		modo.som.tocar_jogada(&"cortada_fraca", bola.fisica.posicao,
			modo.ultimo_res.forca if modo.ultimo_res != null else 0.5)
	var perto := a.posicao_fisica().distance_to(jogador.posicao_fisica()) < DIST_TREMOR
	if perto and (acao == Atleta.Acao.ATAQUE or acao == Atleta.Acao.BLOQUEIO):
		_tremor.adicionar(TremorCamera.TRAUMA_BLOQUEIO if acao == Atleta.Acao.BLOQUEIO
			else TremorCamera.TRAUMA_CORTADA)


## Jogada especial (ver `Modo4x4.jogada_especial`): efeito visual + som extra.
func _ao_jogada(tipo: StringName, a: Atleta, posicao: Vector3) -> void:
	var res := modo.ultimo_res
	var forca := res.forca if res != null else 1.0
	var qualidade := res.qualidade if res != null else 1.0
	efeitos.jogada(tipo, posicao, forca, qualidade, a.lado == jogador.lado, _ajudas)
	if modo.som != null:
		modo.som.tocar_jogada(tipo, posicao, forca, qualidade)


# ---------------- A cada quadro ----------------

## `dt_real`: tempo real do quadro (o tremor não deve ficar lento na câmera lenta).
func atualizar(dt_real: float, delta: float, ajudas: bool) -> void:
	_ajudas = ajudas
	_ponto_bola.global_position = bola.fisica.posicao
	var desl := _tremor.deslocamento(dt_real)
	var rot := _tremor.rotacao(dt_real)
	# Tremor desligado nas configurações: a câmera fica firme.
	pipeline.tremor_deslocamento = desl if Sessao.tremor_camera else Vector3.ZERO
	pipeline.tremor_rotacao = rot if Sessao.tremor_camera else Vector3.ZERO
	_atualizar_chamadas()
	if ajudas:
		_atualizar_anel_tempo(delta)
		_atualizar_previsao()
	else:
		_anel_tempo.esconder()
		_previsao.esconder()


func _atualizar_chamadas() -> void:
	var quem: Atleta = modo.contexto.chamada
	if modo.vozes == null and quem != null and quem != _chamada_anterior and _baloes.has(quem):
		_baloes[quem].falar("MINHA!")
	_chamada_anterior = quem


## Marca suave no chão de onde a bola vai cair (enquanto está em jogo e ainda no ar).
func _atualizar_previsao() -> void:
	var c := modo.contexto
	if c.fase != ContextoJogo.Fase.BOLA_EM_JOGO or not bola.ativa or bola.fisica.posicao.y < 0.4:
		_previsao.esconder()
		return
	var p := c.previsao_ponto
	_previsao.mostrar(p, ContextoJogo.lado_do_ponto(p) == jogador.lado)


## Anel que fecha no ponto onde a bola chega à altura da manchete/toque do jogador.
func _atualizar_anel_tempo(delta: float) -> void:
	var c := modo.contexto
	var vindo := c.fase == ContextoJogo.Fase.BOLA_EM_JOGO and bola.ativa \
		and ContextoJogo.lado_do_ponto(c.previsao_ponto) == jogador.lado \
		and (c.chamada == null or c.chamada == jogador) and c.ultimo_toque != jogador
	if not vindo:
		_anel_tempo.esconder()
		_anel_total = 0.0
		return
	_t_previsao -= delta
	if _t_previsao > 0.0:
		return
	_t_previsao = INTERVALO_PREVISAO
	var acao := Atleta.Acao.TOQUE if c.papel(jogador) == ContextoJogo.Papel.LEVANTADOR \
		and c.toques_de(jogador.lado) == 1 else Atleta.Acao.MANCHETE
	var altura := jogador.ponto_contato(acao).y
	var r := _prever_chegada(altura)
	if r.is_empty() or r["tempo"] > TEMPO_ANEL_MAX:
		_anel_tempo.esconder()
		_anel_total = 0.0
		return
	var p: Vector3 = r["ponto"]
	var pj := jogador.posicao_fisica()
	if Vector2(p.x - pj.x, p.z - pj.z).length() > TEMPO_ANEL_MAX * jogador.config.vel_max_frente:
		_anel_tempo.esconder()  # longe demais para alcançar: não é bola do jogador
		return
	if _anel_total <= 0.0:
		_anel_total = r["tempo"]
	_anel_tempo.mostrar(p, r["tempo"], _anel_total)


## Quando e onde a bola desce até `altura` (simulação rápida da física, sem efeitos).
func _prever_chegada(altura: float) -> Dictionary:
	_sim.copiar_de(bola.fisica)
	var t := 0.0
	while t < TEMPO_PREVISAO_MAX:
		_sim.passo(PASSO_PREVISAO)
		t += PASSO_PREVISAO
		if _sim.velocidade.y < 0.0 and _sim.posicao.y <= altura:
			return {"ponto": _sim.posicao, "tempo": t}
	return {}
