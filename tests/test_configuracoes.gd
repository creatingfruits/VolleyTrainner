## Configurações do jogador: salvar/carregar no aparelho, restaurar padrão, limites e a tela.
extends CasoTeste


func test_salva_carrega_e_restaura() -> void:
	var cfg := ConfigFile.new()
	var tinha := cfg.load(Sessao.ARQUIVO_CONFIG) == OK
	Sessao.restaurar_padrao()
	Sessao.definir("qualidade", 2)
	Sessao.definir("volume_voz", 0.4)
	Sessao.definir("tremor_camera", false)
	Sessao.salvar_preferencias()
	Sessao.restaurar_padrao()
	verificar_igual(Sessao.qualidade, 1, "restaurar volta a qualidade equilibrada")
	Sessao.carregar_preferencias()
	verificar_igual(Sessao.qualidade, 2, "qualidade salva no aparelho")
	verificar_perto(Sessao.volume_voz, 0.4, 0.001, "volume das vozes salvo")
	verificar(not Sessao.tremor_camera, "tremor desligado salvo")
	verificar_igual(Sessao.fator_resolucao(), Sessao.FATOR_RESOLUCAO_POR_QUALIDADE[2], "BONITA = mais resolução")
	# Limpa: volta ao padrão no arquivo (ou ao que havia antes).
	Sessao.restaurar_padrao()
	Sessao.salvar_preferencias()
	if tinha:
		cfg.save(Sessao.ARQUIVO_CONFIG)


func test_limites() -> void:
	Sessao.definir("volume_geral", 3.0)
	verificar_perto(Sessao.volume_geral, 1.0, 0.0001, "volume não passa de 100%")
	Sessao.definir("qualidade", 9)
	verificar_igual(Sessao.qualidade, 2, "qualidade limitada")
	Sessao.definir("sensibilidade", 0.0)
	verificar(Sessao.sensibilidade > 0.0, "sensibilidade nunca zera")
	Sessao.restaurar_padrao()


func test_tela_tem_todas_as_preferencias() -> void:
	var chaves := {}
	for aba in TelaConfiguracoes.LINHAS:
		for linha in aba:
			chaves[linha[0]] = true
	for k in Sessao.CHAVES:
		verificar(chaves.has(k), "a tela de configurações mostra: " + k)
	var t := TelaConfiguracoes.new()
	(Engine.get_main_loop() as SceneTree).root.add_child(t)  # a barra só avisa dentro da árvore
	verificar(t.controles_por_chave.has("qualidade"), "aba de gráficos monta")
	t._mostrar_aba(2)
	verificar(t.controles_por_chave.has("volume_voz"), "aba de som monta")
	var mudou := [""]
	t.mudou.connect(func(k): mudou[0] = k)
	(t.controles_por_chave["volume_voz"] as HSlider).value = 0.5
	verificar_igual(mudou[0], "volume_voz", "mexer na barra avisa a mudança")
	verificar_perto(Sessao.volume_voz, 0.5, 0.001, "barra muda o volume")
	Sessao.restaurar_padrao()
	t.free()


func test_menu_tem_configuracoes() -> void:
	var script: GDScript = load("res://ui/tela_titulo.gd")
	verificar(script.source_code.contains("CONFIGURAÇÕES"), "menu tem o botão CONFIGURAÇÕES")
