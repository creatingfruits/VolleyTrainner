## Diagnóstico: bola que cai no chão de um time sem nenhum bot ter se mexido para ela.
## Joga partidas aceleradas e, em cada ponto de bola no chão dentro, mede quanto cada bot do
## time que perdeu andou desde o último toque do adversário (saque ou ataque).
## Uso: godot --headless --path . -s res://tools/diagnosticar_parados.gd -- [partidas] [humano_parado 0/1]
## Com humano_parado=1, o atleta do jogador fica parado (como um jogador que não reagiu).
extends SceneTree

const ACELERACAO := 8.0
const TEMPO_MAX_JOGO := 900.0
## Andou menos que isto (m) = ficou parado.
const PARADO_M := 0.6

var _pos_inicio := {}  # Atleta -> posição no último toque do adversário
var _lado_toque := 0
var _tipo_toque := -1
var _stats := {"pontos_chao": 0, "ninguem_mexeu": 0, "por_tipo": {}, "humano_mais_perto": 0, "exemplos": []}


func _initialize() -> void:
	Engine.physics_ticks_per_second = int(120 * ACELERACAO)
	Engine.time_scale = ACELERACAO
	Engine.max_physics_steps_per_frame = 64
	_rodar.call_deferred()


func _rodar() -> void:
	var args := OS.get_cmdline_user_args()
	var partidas := int(args[0]) if args.size() > 0 else 2
	var humano_parado := args.size() > 1 and args[1] == "1"
	Sessao.autojogo = not humano_parado
	for i in partidas:
		await _partida(i)
	print("pontos com bola no chão dentro: ", _stats["pontos_chao"])
	print("time inteiro parado (bots andaram < %.1f m): %d" % [PARADO_M, _stats["ninguem_mexeu"]])
	print("por último toque do adversário: ", _stats["por_tipo"])
	print("bola caiu mais perto do humano: ", _stats["humano_mais_perto"])
	for e in _stats["exemplos"]:
		print("  ", e)
	quit(0)


func _partida(indice: int) -> void:
	var cena: Node = load("res://scenes/jogo.tscn").instantiate()
	root.add_child(cena)
	var modo: Modo4x4 = cena.modo
	var fim := [false]
	modo.partida_acabou.connect(func(_r): fim[0] = true)
	modo.contato_feito.connect(func(a: Atleta, acao: Atleta.Acao, _q: float):
		if a.lado != _lado_toque or acao == Atleta.Acao.SAQUE_BATER:
			_lado_toque = a.lado
			_tipo_toque = acao
			for b in modo.contexto.atletas:
				_pos_inicio[b] = b.posicao_fisica())
	modo.ponto_marcado.connect(func(vencedor: int, motivo: int, _d: String, _t: int, _l: int, chao: Vector3):
		if motivo != Arbitro.Motivo.BOLA_NO_CHAO_DENTRO:
			return
		_stats["pontos_chao"] += 1
		var perdedor := -vencedor
		var andou_max := 0.0
		var mais_perto: Atleta = null
		var d_min := INF
		for b in modo.contexto.atletas_do_lado(perdedor):
			var d := Vector2(b.posicao_fisica().x - chao.x, b.posicao_fisica().z - chao.z).length()
			if d < d_min:
				d_min = d
				mais_perto = b
			if b == modo.jogador and not Sessao.autojogo:
				continue
			if _pos_inicio.has(b):
				andou_max = maxf(andou_max, (b.posicao_fisica() - _pos_inicio[b]).length())
		if mais_perto == modo.jogador:
			_stats["humano_mais_perto"] += 1
		if andou_max < PARADO_M:
			_stats["ninguem_mexeu"] += 1
			var nome: String = Atleta.Acao.keys()[_tipo_toque] if _tipo_toque >= 0 else "?"
			_stats["por_tipo"][nome] = _stats["por_tipo"].get(nome, 0) + 1
			if _stats["exemplos"].size() < 12:
				_stats["exemplos"].append("partida %d t=%.1f lado=%d último=%s chão=%s perto=%s (%.1f m)" % [
					indice, modo.tempo, perdedor, nome, chao, modo.contexto.papel(mais_perto), d_min]))
	while not fim[0] and modo.tempo < TEMPO_MAX_JOGO:
		await physics_frame
	cena.queue_free()
	await process_frame
