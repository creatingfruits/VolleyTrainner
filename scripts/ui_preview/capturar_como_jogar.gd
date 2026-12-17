## Tira screenshots de todas as páginas da tela COMO JOGAR.
## Uso: xvfb-run -a -s "-screen 0 1280x720x24" godot --path . --rendering-driver opengl3 \
##   -s res://scripts/ui_preview/capturar_como_jogar.gd -- <pasta> [largura altura]
extends SceneTree


func _initialize() -> void:
	_capturar.call_deferred()


func _capturar() -> void:
	var args := OS.get_cmdline_user_args()
	var saida: String = args[0] if args.size() > 0 else "user://como_jogar"
	if args.size() >= 3:
		root.get_window().size = Vector2i(int(args[1]), int(args[2]))
	DirAccess.make_dir_recursive_absolute(saida)
	var tela := TelaComoJogar.new()
	root.add_child(tela)
	for i in tela.total_paginas():
		tela.ir_para(i)
		for q in 20:
			await process_frame
		var img := root.get_texture().get_image()
		img.save_png("%s/pagina_%d.png" % [saida, i + 1])
	quit(0)
