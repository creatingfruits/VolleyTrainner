## Estatística rápida das jogadas criativas dos bots: roda vários rallies só de bots (sem gráficos)
## e imprime quantas vezes cada jogada aconteceu, os toques por rally e como os rallies acabam.
## Uso: godot --headless --path . -s res://tools/estatistica_bots.gd -- [nivel] [rallies]
extends SceneTree


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	var nivel: String = args[0] if args.size() > 0 else "avancado"
	var n := int(args[1]) if args.size() > 1 else 40
	var cfg: ConfigBot = load("res://data/bot_%s.tres" % nivel)
	var form: Formacao4x4 = load("res://data/formacao_4x4.tres")
	var total := {}
	var toques := 0
	var ordem := [2, 3, 1, 0, 6, 7, 5, 4]
	var fim_chao := 0
	var erros := 0
	for r in n:
		var sim := SimuladorRally.new(cfg, cfg, form, r + 101)
		sim.variar_atletas()
		sim.comecar_saque(ordem[r % ordem.size()])
		for _i in 360:
			sim.passo()
		sim.autorizar_saque()
		sim.rodar(20.0)
		toques += sim.toques.size()
		# Levantamentos (2º toque) que viraram ataque do próprio time no toque seguinte.
		for j in sim.toques.size() - 1:
			var t: SimuladorRally.Toque = sim.toques[j]
			if t.toque_do_lado != 2:
				continue
			var prox: SimuladorRally.Toque = sim.toques[j + 1]
			var atacou := prox.atleta.lado == t.atleta.lado and prox.acao == Atleta.Acao.ATAQUE
			total["~levantamentos"] = int(total.get("~levantamentos", 0)) + 1
			if atacou:
				total["~levantamentos_atacados"] = int(total.get("~levantamentos_atacados", 0)) + 1
		for c in sim.cerebros:
			if c == null:
				continue
			for k in c.contadores:
				total[k] = int(total.get(k, 0)) + int(c.contadores[k])
		sim.liberar()
	print("nivel=%s rallies=%d toques/rally=%.1f" % [nivel, n, float(toques) / n])
	var chaves := total.keys()
	chaves.sort()
	for k in chaves:
		print("  %-24s %d" % [k, total[k]])
	quit(0)
