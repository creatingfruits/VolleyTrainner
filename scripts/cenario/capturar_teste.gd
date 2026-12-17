## Tira screenshots do cenário de teste em várias vistas (jogador, atrás do fundo adversário, aérea).
## Uso: godot --path . --rendering-driver opengl3 -s res://scripts/cenario/capturar_teste.gd -- <pasta> [baixa]
extends SceneTree

const CENA := "res://scenes/teste_cenario.tscn"
const QUADROS_DE_ESPERA := 30


func _initialize() -> void:
	_capturar.call_deferred()


func _capturar() -> void:
	var args := OS.get_cmdline_user_args()
	var saida: String = args[0] if args.size() > 0 else "user://screenshots"
	DirAccess.make_dir_recursive_absolute(saida)
	# Segundo argumento opcional "baixa": renderiza o 3D a 1/3 da resolução (como o jogo pixelado).
	if args.size() > 1 and args[1] == "baixa":
		root.scaling_3d_scale = 1.0 / 3.0
		saida += "/baixa"
		DirAccess.make_dir_recursive_absolute(saida)
	var cena: Node3D = (load(CENA) as PackedScene).instantiate()
	root.add_child(cena)
	var aerea := Camera3D.new()
	aerea.fov = 60.0
	cena.add_child(aerea)
	aerea.look_at_from_position(Vector3(22, 26, 30), Vector3(0, 0, -2))
	var vistas := {
		"1_jogador": cena.get_node("CameraJogador"),
		"2_fundo": cena.get_node("CameraFundo"),
		"3_aerea": aerea,
	}
	for nome: String in vistas:
		(vistas[nome] as Camera3D).make_current()
		for i in QUADROS_DE_ESPERA:
			await process_frame
		var img := root.get_texture().get_image()
		img.save_png("%s/%s.png" % [saida, nome])
		print("screenshot: ", nome)
	print("draw calls: ", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME),
		" objetos: ", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_OBJECTS_IN_FRAME),
		" primitivas: ", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME))
	quit(0)
