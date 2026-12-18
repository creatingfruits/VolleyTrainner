## Executor dos testes: godot --headless --path . -s res://tests/run_tests.gd
## Sai com código 1 se algum teste falhar (assim o GitHub mostra ❌).
## Filtro opcional: ... -- test_bots (só os arquivos cujo nome contém algum dos textos).
extends SceneTree


func _initialize() -> void:
	# Roda no primeiro quadro: aí a árvore já está ativa e nós postos na raiz entram nela de verdade.
	_rodar.call_deferred()


func _rodar() -> void:
	var total := 0
	var falhou := 0
	var filtros := OS.get_cmdline_user_args()
	for arquivo in DirAccess.get_files_at("res://tests"):
		if not (arquivo.begins_with("test_") and arquivo.ends_with(".gd")):
			continue
		if not filtros.is_empty() and not Array(filtros).any(func(f): return f in arquivo):
			continue
		var script: GDScript = load("res://tests/" + arquivo)
		for metodo in script.get_script_method_list():
			var nome: String = metodo["name"]
			if not nome.begins_with("test_"):
				continue
			var orfaos_antes := Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT)
			var caso: CasoTeste = script.new()
			caso.call(nome)
			await process_frame  # deixa os queue_free() acontecerem antes de contar
			# Nó criado fora da árvore e não liberado = vazamento (aparece como "leaked at exit").
			var orfaos := Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT) - orfaos_antes
			if orfaos > 0:
				print("  AVISO %s :: %s deixou %d nó(s) sem liberar" % [arquivo, nome, orfaos])
			total += 1
			if caso.falhas.is_empty():
				print("  ok   %s :: %s" % [arquivo, nome])
			else:
				falhou += 1
				print("  FALHA %s :: %s" % [arquivo, nome])
				for f in caso.falhas:
					print("        - " + f)
	print("\n%d testes, %d falhas" % [total, falhou])
	quit(1 if falhou > 0 or total == 0 else 0)
