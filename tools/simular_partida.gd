## Simula uma partida inteira 4x4 sem tela, com todos (inclusive "você") jogando como bots.
## Uso: godot --headless --path . -s res://tools/simular_partida.gd
## Sai com código 1 se a partida não terminar ou se algo parecer errado.
extends SceneTree

const ACELERACAO := 8.0
const TEMPO_MAX_JOGO := 900.0

var _resumo := {}
var _pontos := 0
var _motivos := {}
var _toques := 0


func _initialize() -> void:
	Sessao.autojogo = true
	# Acelera mantendo o passo da física em 1/120 s (time_scale sozinho aumentaria o passo).
	Engine.physics_ticks_per_second = int(120 * ACELERACAO)
	Engine.time_scale = ACELERACAO
	Engine.max_physics_steps_per_frame = 64
	_rodar.call_deferred()


func _rodar() -> void:
	var cena: Node = load("res://scenes/jogo.tscn").instantiate()
	root.add_child(cena)
	var modo: Modo4x4 = cena.modo
	modo.partida_acabou.connect(func(r): _resumo = r)
	var seq := PackedStringArray()
	var siglas := ["-", "M", "T", "A", "B", "SL", "S", "P"]
	modo.contato_feito.connect(func(a, ac, q): _toques += 1; seq.append("%s%d%s(%.1f)" % ["+" if a.lado > 0 else "-", a.id_jogador, siglas[ac], q]))
	modo.arbitro.ponto.connect(func(_l, m, d):
		_pontos += 1
		_motivos[m] = _motivos.get(m, 0) + 1
		print(" ".join(seq), "  => ", d)
		seq.clear())
	while _resumo.is_empty() and modo.tempo < TEMPO_MAX_JOGO:
		await process_frame
	var nomes := Arbitro.Motivo.keys()
	var txt := PackedStringArray()
	for m in _motivos:
		txt.append("%s=%d" % [nomes[m], _motivos[m]])
	print("RESULTADO: %s" % modo.placar.texto_placar())
	print("pontos=%d toques=%d (%.1f por rally) tempo_jogo=%.0fs" % [_pontos, _toques,
		float(_toques) / maxf(_pontos, 1), modo.tempo])
	print("motivos: " + ", ".join(txt))
	# Libera a cena e espera o servidor de áudio soltar os sons antes de sair (sem "leaked at exit").
	cena.queue_free()
	for _i in 10:
		await process_frame
	quit(0 if not _resumo.is_empty() else 1)
