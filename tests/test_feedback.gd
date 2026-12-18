## Componentes de feedback visual: criam sem tela (headless), APIs respondem e o rastro não cresce.
extends CasoTeste

const PONTO := Vector3(1.0, 0.0, 3.0)
const DT := 1.0 / 60.0


func test_anel_tempo_fecha_e_fica_ouro_na_janela() -> void:
	var a := AnelTempo.new()
	a.mostrar(PONTO, 1.0, 1.0)
	verificar(a.visible, "anel aparece")
	verificar_perto(a.raio_externo(), a.raio_inicial, 0.001, "começa aberto")
	verificar(not a.na_janela(), "fora da janela no começo")
	a.avancar(1.0)
	verificar_perto(a.raio_externo(), a.raio_alvo, 0.001, "fecha no alvo")
	verificar(a.na_janela(), "na janela no encontro")
	a.avancar(a.tempo_apos_encontro + 0.1)
	verificar(not a.visible, "some depois do encontro")
	a.mostrar(PONTO, 0.5, 0.0)  # total 0 não pode dividir por zero
	verificar(a.visible, "aceita tempo_total 0")
	a.esconder()
	verificar(not a.visible, "esconder")
	a.free()


func test_rastro_buffer_nao_cresce() -> void:
	var r := RastroBola.new()
	var cap := r.capacidade()
	r.ativar(DesenhoChao.COR_CORAL)
	verificar(r.ativo(), "ativo")
	for i in 500:
		r.registrar_ponto(Vector3(i * 0.5, 1.0, 0.0))
	verificar_igual(r.quantidade_pontos(), RastroBola.MAX_PONTOS, "guarda no máximo MAX_PONTOS")
	verificar_igual(r.capacidade(), cap, "buffer não cresce")
	# Pontos colados não entram (só arrastam a cabeça).
	r.limpar()
	for i in 50:
		r.registrar_ponto(Vector3(0.0, 1.0, i * 0.001))
	verificar_igual(r.quantidade_pontos(), 1, "pontos muito perto viram um só")
	r.registrar_ponto(Vector3(0.0, 1.0, 5.0))
	r.envelhecer(r.vida_ponto + 0.01)
	verificar_igual(r.quantidade_pontos(), 0, "pontos velhos somem")
	r.desativar()
	verificar(not r.ativo(), "desativa")
	r.free()


func test_marca_queda_dentro_fora_e_some() -> void:
	var m := MarcaQueda.new()
	m.marcar(PONTO, true)
	verificar(m.visible, "marca dentro aparece")
	m.marcar(PONTO, false)
	verificar(m.visible, "marca fora aparece")
	m.avancar(m.duracao * 0.5)
	verificar(m.visible, "ainda visível no meio")
	m.avancar(m.duracao)
	verificar(not m.visible, "some sozinha")
	m.free()


func test_popup_e_placar() -> void:
	var p := PopupPonto.new()
	p.mostrar(12, 6, true, "CORTADA!", "Ponto do seu time")
	verificar(p.visible, "popup aparece")
	verificar_igual(p.texto_pontos(), "12 – 6", "popup mostra o placar")
	p.mostrar(12, 7, false, "FORA", "")
	verificar_igual(p.texto_pontos(), "12 – 7", "popup troca o placar")
	p.esconder()
	verificar(not p.visible, "popup esconde")
	verificar_igual(p.mouse_filter, Control.MOUSE_FILTER_IGNORE, "popup não pega toque")
	p.free()
	var h := PlacarHud.new()
	h.atualizar(14, 13, 1, 1, "SET POINT")
	verificar_igual(h.texto_pontos(), "14 – 13", "placar mostra os pontos")
	h.atualizar(14, 14, 1, 1, "")
	verificar_igual(h.texto_pontos(), "14 – 14", "placar atualiza")
	verificar_igual(h.mouse_filter, Control.MOUSE_FILTER_IGNORE, "placar não pega toque")
	h.free()


func test_anel_time_e_balao() -> void:
	var a := AnelTime.new()
	a.configurar(DesenhoChao.COR_OURO, "LEV")
	a.mostrar_etiqueta(false)
	a.free()
	var b := BalaoFala.new()
	b.falar("MINHA!", 1.0)
	verificar(b.visible, "balão aparece")
	b.avancar(0.5)
	verificar(b.visible, "balão ainda no meio")
	b.avancar(0.6)
	verificar(not b.visible, "balão some sozinho")
	b.falar("", 0.5)  # texto vazio não quebra
	b.free()


func test_flash_e_tremor() -> void:
	var f := FlashImpacto.new()
	f.disparar(PONTO, 1.0)
	verificar(f.visible, "flash aparece")
	f.avancar(f.duracao + 0.01)
	verificar(not f.visible, "flash some")
	f.free()
	var t := TremorCamera.new()
	verificar_igual(t.deslocamento(DT), Vector3.ZERO, "sem trauma, sem tremor")
	t.adicionar(0.6)
	t.adicionar(0.9)
	verificar_perto(t.trauma, 1.0, 0.0001, "trauma limitado a 1")
	t.avancar(DT)
	var d := t.deslocamento(DT)
	var r := t.rotacao(DT)
	verificar(d.length() <= TremorCamera.DESLOC_MAX.length() + 0.0001, "deslocamento dentro do máximo")
	verificar(r.length() <= TremorCamera.ROTACAO_MAX_GRAUS.length() + 0.0001, "giro dentro do máximo")
	t.avancar(2.0)
	verificar_perto(t.trauma, 0.0, 0.0001, "trauma cai até zero")
	verificar_igual(t.rotacao(DT), Vector3.ZERO, "tremor para")


func test_onda_impacto_e_texto_jogada() -> void:
	var o := OndaImpacto.new()
	o.disparar(PONTO, DesenhoChao.COR_OURO, OndaImpacto.Estilo.RAIOS, 2.0, 0.3)
	verificar(o.visible, "onda aparece")
	o.avancar(0.15)
	verificar(o.visible, "onda no meio")
	o.avancar(0.2)
	verificar(not o.visible, "onda some")
	o.disparar(PONTO, DesenhoChao.COR_CORAL, OndaImpacto.Estilo.ANEL, 1.0, 0.0)  # duração 0 não quebra
	o.avancar(0.1)
	verificar(not o.visible, "onda com duração 0 some")
	o.free()
	var t := TextoJogada.new()
	t.mostrar("FINTA!", PONTO, DesenhoChao.COR_OURO)
	verificar(t.visible, "texto aparece")
	verificar_igual(t.texto(), "FINTA!", "texto certo")
	t.avancar(t.duracao + 0.01)
	verificar(not t.visible, "texto some")
	t.free()


func test_flash_tela_e_particulas() -> void:
	var f := FlashTela.new()
	f.disparar(FlashTela.ALFA_PONTO)
	verificar(f.visible, "flash de tela aparece")
	verificar_igual(f.mouse_filter, Control.MOUSE_FILTER_IGNORE, "flash não pega toque")
	f.avancar(f.duracao + 0.01)
	verificar(not f.visible, "flash de tela some")
	f.free()
	var c := ExplosaoParticulas.new(ExplosaoParticulas.Tipo.CONFETE)
	verificar_igual(c.amount, ExplosaoParticulas.CONFETE_QTD, "confete com poucas partículas")
	verificar(c.amount <= 64, "confete barato para celular")
	verificar_igual(c.layers, DesenhoChao.camada_nitida(), "confete na camada nítida")
	c.definir_cores([DesenhoChao.COR_OURO, DesenhoChao.COR_CORAL] as Array[Color])
	# Na árvore, como no jogo (fora dela posicionar no mundo dá erro no console).
	_raiz().add_child(c)
	c.disparar(PONTO)
	verificar(c.ativo(), "confete dispara")
	c.free()


func test_efeitos_jogada_por_tipo() -> void:
	var e := EfeitosJogada.new()
	_raiz().add_child(e)
	e.flash_tela = FlashTela.new()
	var tremor := TremorCamera.new()
	e.tremor = tremor
	e.jogada(&"finta", PONTO, 0.3, 1.0, true, true)
	verificar(e.textos_ativos().has("FINTA!"), "finta mostra FINTA!")
	verificar(e.ondas_ativas() >= 1, "finta abre ondinha")
	e.jogada(&"cortada_forte", PONTO, 1.0, 1.0, false, false)
	verificar(e.ondas_ativas() >= 3, "cortada forte: raios + choque (mesmo sem ajudas)")
	e.jogada(&"bloqueio_quebrado", PONTO, 1.0, 1.0, true, false)
	verificar(e.textos_ativos().has("BLOQUEIO QUEBRADO!"), "quebra mostra texto")
	verificar(e.flash_tela.visible, "quebra dá clarão de tela")
	verificar(tremor.trauma > 0.0, "quebra treme a câmera")
	e.jogada(&"segunda", PONTO, 1.0, 1.0, true, false)
	verificar(e.textos_ativos().has("2ª BOLA!"), "segunda mostra 2ª BOLA!")
	e.esconder_tudo()
	verificar_igual(e.ondas_ativas(), 0, "esconder_tudo limpa ondas")
	# Ajudas visuais desligadas: sem anel de recepção nem rastro de levantamento.
	e.jogada(&"recepcao", PONTO, 1.0, 1.0, true, false)
	verificar_igual(e.ondas_ativas(), 0, "recepção perfeita sem ajudas não desenha anel")
	e.jogada(&"levantamento", PONTO, 1.0, 1.0, true, false)
	verificar(not e.trilha_ativa(), "levantamento sem ajudas não deixa trilha")
	e.jogada(&"recepcao", PONTO, 1.0, 0.95, true, true)
	verificar(e.ondas_ativas() >= 1, "recepção perfeita com ajudas: anel dourado")
	verificar(e.textos_ativos().has("PERFEITA!"), "recepção perfeita mostra texto")
	e.jogada(&"recepcao", PONTO, 1.0, 0.3, true, true)
	verificar_igual(e.textos_ativos().size(), 1, "recepção ruim não ganha texto novo")
	e.jogada(&"levantamento", PONTO, 1.0, 1.0, true, true)
	verificar(e.trilha_ativa(), "levantamento com ajudas: trilha dourada")
	# Muitas jogadas seguidas reaproveitam o banco (não crescem).
	var filhos := e.get_child_count()
	for i in 40:
		e.jogada(&"cortada_forte", PONTO, 0.5, 1.0, true, true)
		e.jogada(&"finta", PONTO, 0.5, 1.0, true, true)
	verificar_igual(e.get_child_count(), filhos, "bancos de efeito não crescem")
	e.ponto(Vector3(0, 0, 4.5), true)
	verificar(e.flash_tela.visible, "ponto nosso dá clarão")
	e.ponto(Vector3(0, 0, -4.5), false)
	e.flash_tela.free()
	e.free()


func test_sons_das_jogadas_existem_e_tocam() -> void:
	var s := SomJogo.new()
	for ev in [SomJogo.FINTA, SomJogo.ATAQUE_FORTE, SomJogo.ATAQUE_FRACO, SomJogo.BLOQUEIO_PAREDAO,
			SomJogo.BLOQUEIO_TOQUE, SomJogo.BLOQUEIO_QUEBRADO, SomJogo.LEVANTAMENTO, SomJogo.SEGUNDA,
			SomJogo.RECEPCAO_BOA, SomJogo.RECEPCAO_RUIM, SomJogo.TORCIDA_PONTO_NOSSO,
			SomJogo.TORCIDA_PONTO_DELES, SomJogo.TORCIDA_SWELL]:
		verificar(s.quantidade_variacoes(ev) >= 1, "som %s carregado" % ev)
	# Fora da árvore não toca, mas não pode quebrar para nenhum tipo.
	for tipo in [&"finta", &"cortada_forte", &"cortada_fraca", &"bloqueio_ponto", &"bloqueio_toque",
			&"bloqueio_quebrado", &"levantamento", &"segunda", &"recepcao", &"saque"]:
		s.tocar_jogada(tipo, PONTO, 0.7, 0.9)
	s.tocar_torcida_ponto(true)
	s.tocar_torcida_ponto(false)
	s.free()


func _raiz() -> Window:
	return (Engine.get_main_loop() as SceneTree).root
