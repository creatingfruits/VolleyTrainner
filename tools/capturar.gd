## Tira screenshots das cenas principais (usado no GitHub Actions com xvfb).
## Uso: godot --path . --rendering-driver opengl3 -s res://tools/capturar.gd -- <pasta_saida>
extends SceneTree

## Cena -> nome do arquivo. Novas cenas entram aqui.
const CENAS := {
	"res://scenes/main.tscn": "01_titulo",
}
const QUADROS_DE_ESPERA := 30


func _initialize() -> void:
	_capturar_todas.call_deferred()


func _capturar_todas() -> void:
	var args := OS.get_cmdline_user_args()
	var saida: String = args[0] if args.size() > 0 else "user://screenshots"
	DirAccess.make_dir_recursive_absolute(saida)
	for caminho in CENAS:
		var cena: Node = load(caminho).instantiate()
		root.add_child(cena)
		for i in QUADROS_DE_ESPERA:
			await process_frame
		var img := root.get_texture().get_image()
		var arquivo := "%s/%s.png" % [saida, CENAS[caminho]]
		img.save_png(arquivo)
		print("screenshot: ", arquivo)
		cena.queue_free()
		await process_frame
	quit(0)
