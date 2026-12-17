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
