## Tira screenshots das cenas principais (usado no GitHub Actions com xvfb).
## Uso: godot --path . --rendering-driver opengl3 -s res://tools/capturar.gd -- <pasta_saida>
extends SceneTree

## Cena -> nome do arquivo. Novas cenas entram aqui.
const CENAS := {
	"res://scenes/main.tscn": "01_titulo",
	"res://scenes/jogo.tscn": "02_jogo",
	"res://scenes/teste_cenario.tscn": "05_cenario_fundo",
}
## Cenas em que também se tira uma foto com a bola no ar (lançamento de teste).
const COM_BOLA := {"res://scenes/jogo.tscn": ["03_flutuante", "04_ataque"]}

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
		for nome in COM_BOLA.get(caminho, []):
			await _foto_com_bola(cena, nome, saida)
		cena.queue_free()
		await process_frame
	quit(0)


func _foto_com_bola(cena: Node, nome: String, saida: String) -> void:
	var treino: TreinoLivre = cena.treino
	treino.tipo = TreinoLivre.Tipo.ATAQUE if nome.ends_with("ataque") else TreinoLivre.Tipo.FLUTUANTE
	treino.pedir_lancamento()
	# Espera pelo tempo de voo da própria simulação (independe do fps do xvfb).
	var voo := 0.35 if nome.ends_with("ataque") else 0.75
	var limite := 2000
	while limite > 0 and not (treino.bola.ativa and treino.bola.fisica.tempo >= voo):
		limite -= 1
		await process_frame
	var arquivo := "%s/%s.png" % [saida, nome]
	root.get_texture().get_image().save_png(arquivo)
	print("screenshot: ", arquivo)
	for i in 200:
		await process_frame
