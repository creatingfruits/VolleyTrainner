## Executor dos testes: godot --headless --path . -s res://tests/run_tests.gd
## Sai com código 1 se algum teste falhar (assim o GitHub mostra ❌).
extends SceneTree


func _initialize() -> void:
	var total := 0
	var falhou := 0
	for arquivo in DirAccess.get_files_at("res://tests"):
		if not (arquivo.begins_with("test_") and arquivo.ends_with(".gd")):
			continue
		var script: GDScript = load("res://tests/" + arquivo)
		for metodo in script.get_script_method_list():
			var nome: String = metodo["name"]
			if not nome.begins_with("test_"):
				continue
			var caso: CasoTeste = script.new()
			caso.call(nome)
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
