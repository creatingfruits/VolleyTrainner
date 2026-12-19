## Diagnóstico: o que acontece depois que a bola bate no bloqueio (alguém recupera ou cai?).
## Uso: godot --headless --path . -s res://tools/diagnosticar_bloqueio.gd -- [segundos_de_jogo]
extends SceneTree

const ACELERACAO := 8.0
var _apos_bloqueio := false
var _lado_bloqueio := 0
var _stats := {}
var _modo: Modo4x4


func _initialize() -> void:
	Engine.physics_ticks_per_second = int(120 * ACELERACAO)
	Engine.time_scale = ACELERACAO
	Engine.max_physics_steps_per_frame = 64
	_rodar.call_deferred()


func _inc(k: String) -> void:
	_stats[k] = _stats.get(k, 0) + 1


func _rodar() -> void:
	var args := OS.get_cmdline_user_args()
	var segundos := float(args[0]) if args.size() > 0 else 600.0
	Sessao.autojogo = true
	var cena: Node = load("res://scenes/jogo.tscn").instantiate()
	root.add_child(cena)
	_modo = cena.modo
	_modo.contato_feito.connect(func(a: Atleta, acao: Atleta.Acao, _q: float):
		if _apos_bloqueio:
			_inc("depois: tocou o time que %s" % ("bloqueou" if a.lado == _lado_bloqueio else "atacou"))
			_apos_bloqueio = false
		if acao == Atleta.Acao.BLOQUEIO:
			_apos_bloqueio = true
			_lado_bloqueio = a.lado
			_inc("toques de bloqueio"))
	_modo.ponto_marcado.connect(func(vencedor: int, motivo: int, _d: String, _t: int, _l: int, chao: Vector3):
		if _apos_bloqueio:
			var lado_chao := 1 if chao.z > 0 else -1
			var dentro := _modo.quadra.ponto_dentro(chao, 0.0)
			_inc("depois: caiu %s no lado de quem %s" % ["dentro" if dentro else "fora",
				"bloqueou" if lado_chao == _lado_bloqueio else "atacou"])
			_apos_bloqueio = false)
	while _modo.tempo < segundos:
		await physics_frame
	for k in _stats:
		print(k, ": ", _stats[k])
	quit(0)
