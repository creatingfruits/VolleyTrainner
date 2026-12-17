## Tela COMO JOGAR: monta sem erro, troca de página e avisa quando fecha.
extends CasoTeste


func test_navegacao_paginas() -> void:
	var t := TelaComoJogar.new()
	t.montar()
	verificar(t.total_paginas() >= 6, "tem as 6 páginas")
	verificar_igual(t.pagina, 0, "começa na primeira página")
	t.anterior()
	verificar_igual(t.pagina, 0, "não volta antes da primeira")
	t.proxima()
	verificar_igual(t.pagina, 1, "PRÓXIMO avança")
	t.ir_para(99)
	verificar_igual(t.pagina, t.total_paginas() - 1, "ir_para fica dentro do limite")
	t.anterior()
	verificar_igual(t.pagina, t.total_paginas() - 2, "VOLTAR recua")
	t._deslizar(Vector2(-200, 10))
	verificar_igual(t.pagina, t.total_paginas() - 1, "arrastar para a esquerda avança")
	t._deslizar(Vector2(200, 10))
	verificar_igual(t.pagina, t.total_paginas() - 2, "arrastar para a direita volta")
	t._deslizar(Vector2(30, 0))
	verificar_igual(t.pagina, t.total_paginas() - 2, "arrasto curto não troca de página")
	t.free()


func test_fechar_emite_sinal() -> void:
	var t := TelaComoJogar.new()
	t.montar()
	var vezes := [0]
	t.fechar.connect(func(): vezes[0] += 1)
	t.fechar_tela()
	verificar_igual(vezes[0], 1, "FECHAR emite 'fechar'")
	t.ir_para(t.total_paginas() - 1)
	t.proxima()
	verificar_igual(vezes[0], 2, "ENTENDI! na última página também fecha")
	t.free()


func test_menu_tem_botao_como_jogar() -> void:
	var script: GDScript = load("res://ui/tela_titulo.gd")
	verificar(script != null and script.can_instantiate(), "tela_titulo.gd compila")
	verificar(script.source_code.contains("COMO JOGAR"), "menu tem o botão COMO JOGAR")
