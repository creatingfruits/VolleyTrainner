## Mede a passada e o salto dos bots no ataque: rapidez na decolagem, carga, impulso e
## altura do contato. Uso: godot --headless --path . -s res://tools/medir_passada.gd -- [segundos]
extends SceneTree

const ACELERACAO := 8.0
var _dados: Array = []  # [rapidez, carga, impulso, com_passada]
var _alturas: Array = []


func _initialize() -> void:
	Engine.physics_ticks_per_second = int(120 * ACELERACAO)
	Engine.time_scale = ACELERACAO
	Engine.max_physics_steps_per_frame = 64
	_rodar.call_deferred()


func _rodar() -> void:
	var args := OS.get_cmdline_user_args()
	var segundos := float(args[0]) if args.size() > 0 else 240.0
	Sessao.autojogo = true
	var cena: Node = load("res://scenes/jogo.tscn").instantiate()
	root.add_child(cena)
	var modo: Modo4x4 = cena.modo
	for a in modo.contexto.atletas:
		a.saltou.connect(func(imp: float):
			if modo.cerebros.has(a) and modo.cerebros[a]._plano == CerebroBot.Plano.ATACAR \
					and modo.cerebros[a]._acao == Atleta.Acao.ATAQUE:
				_dados.append([Vector2(a.velocidade.x, a.velocidade.z).length() / a.config.conserva_horizontal_salto,
					a.carga, imp, a.salto_com_passada]))
	modo.contato_feito.connect(func(a: Atleta, acao: Atleta.Acao, _q: float):
		if acao == Atleta.Acao.ATAQUE:
			_alturas.append(modo.bola.fisica.posicao.y))
	while modo.tempo < segundos:
		await physics_frame
	var n := maxi(_dados.size(), 1)
	var soma := [0.0, 0.0, 0.0, 0]
	for d in _dados:
		soma[0] += d[0]; soma[1] += d[1]; soma[2] += d[2]; soma[3] += 1 if d[3] else 0
	print("saltos de ataque: %d  rapidez média %.2f m/s  carga média %.2f  impulso médio %.2f m  com passada %d%%" % [
		_dados.size(), soma[0] / n, soma[1] / n, soma[2] / n, 100 * soma[3] / n])
	var h := 0.0
	for x in _alturas:
		h += x
	print("ataques: %d  altura média do contato %.2f m" % [_alturas.size(), h / maxf(_alturas.size(), 1)])
	quit(0)
