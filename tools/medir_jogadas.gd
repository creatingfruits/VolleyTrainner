## Mede o resultado de cada jogada do levantador bot (ponta, meia, tempo, chutada, segunda...):
## quantas viraram ataque, quantas foram ponto do time e quantas foram perdidas.
## Uso: godot --headless --path . -s res://tools/medir_jogadas.gd -- [segundos_de_jogo]
extends SceneTree

const ACELERACAO := 8.0
var _stats := {}  # nome -> {sets, ataques, pontos, perdidas}
var _pendente := &""
var _lado := 0
var _atacou := false


func _initialize() -> void:
	Engine.physics_ticks_per_second = int(120 * ACELERACAO)
	Engine.time_scale = ACELERACAO
	Engine.max_physics_steps_per_frame = 64
	_rodar.call_deferred()


func _s(nome: StringName) -> Dictionary:
	if not _stats.has(nome):
		_stats[nome] = {"sets": 0, "ataques": 0, "pontos": 0, "perdidas": 0, "erro_ataque": 0}
	return _stats[nome]


func _rodar() -> void:
	var args := OS.get_cmdline_user_args()
	var segundos := float(args[0]) if args.size() > 0 else 600.0
	Sessao.autojogo = true
	var cena: Node = load("res://scenes/jogo.tscn").instantiate()
	root.add_child(cena)
	var modo: Modo4x4 = cena.modo
	modo.contato_feito.connect(func(a: Atleta, acao: Atleta.Acao, _q: float):
		if _pendente != &"" and a.lado == _lado and not _atacou:
			if acao == Atleta.Acao.ATAQUE or (acao == Atleta.Acao.TOQUE and modo.contexto.toques_lado == 3):
				_s(_pendente)["ataques"] += 1
				_atacou = true
				return
		if a.lado != _lado and _pendente != &"":
			_pendente = &""
		if modo.cerebros.has(a) and modo.contexto.toques_lado == 2 and a.lado == a.lado:
			var c: CerebroBot = modo.cerebros[a]
			if c._plano == CerebroBot.Plano.LEVANTAR or acao == Atleta.Acao.TOQUE:
				_pendente = &"segunda" if c._segunda else c._nome_jogada
				_lado = a.lado
				_atacou = false
				_s(_pendente)["sets"] += 1)
	modo.ponto_marcado.connect(func(vencedor: int, _m: int, _d: String, tipo: int, lado_ult: int, _c: Vector3):
		if _pendente != &"":
			if vencedor == _lado:
				_s(_pendente)["pontos"] += 1
			elif not _atacou:
				_s(_pendente)["perdidas"] += 1
			elif lado_ult == _lado:
				_s(_pendente)["erro_ataque"] += 1
		_pendente = &"")
	var cansaco_max := 0.0
	var soma_cansaco := 0.0
	var amostras := 0
	var dificuldade := int(args[1]) if args.size() > 1 else Sessao.dificuldade
	if dificuldade != Sessao.dificuldade:
		push_warning("dificuldade só vale antes de criar a cena")
	while modo.tempo < segundos:
		await physics_frame
		if modo.contexto.fase == ContextoJogo.Fase.BOLA_EM_JOGO:
			for a in modo.contexto.atletas:
				cansaco_max = maxf(cansaco_max, a.cansaco)
				soma_cansaco += a.cansaco
				amostras += 1
	print("cansaço: médio %.2f · máximo %.2f" % [soma_cansaco / maxf(amostras, 1), cansaco_max])
	print("placar: ", modo.placar.texto_placar())
	for k in _stats:
		print(k, ": ", _stats[k])
	var cont := {}
	for c in modo.cerebros.values():
		for k in c.contadores:
			cont[k] = cont.get(k, 0) + c.contadores[k]
	print("contadores: ", cont)
	quit(0)
