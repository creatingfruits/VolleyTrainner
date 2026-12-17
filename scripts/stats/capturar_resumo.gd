## Prévia da tela de resumo com dados de exemplo (para conferir o visual).
## Uso: xvfb-run -a -s "-screen 0 1280x720x24" godot --path . --rendering-driver opengl3 \
##        -s res://scripts/stats/capturar_resumo.gd -- <pasta_saida>
## Gera resumo_<largura>x<altura>.png em alguns formatos de tela.
extends SceneTree

const QUADROS_DE_ESPERA := 8
const TAMANHOS := [Vector2i(1280, 720), Vector2i(1600, 720), Vector2i(2400, 1080)]
const NOSSO := [0, 1, 2, 3]
const DELES := [4, 5, 6, 7]
const JOGADOR := 0
const E := preload("res://scripts/rules/estatisticas.gd")


func _initialize() -> void:
	_capturar.call_deferred()


func _capturar() -> void:
	var args := OS.get_cmdline_user_args()
	var saida: String = args[0] if args.size() > 0 else "user://resumo"
	DirAccess.make_dir_recursive_absolute(saida)
	var est := _dados_exemplo()
	for tam in TAMANHOS:
		root.size = tam
		var tela := TelaResumo.new()
		root.add_child(tela)
		tela.mostrar(est.resumo_jogador(JOGADOR),
			{"nosso": est.resumo_time(NOSSO), "adversario": est.resumo_time(DELES)},
			"15 x 12", true, est.ponto_mais_fraco(JOGADOR))
		for i in QUADROS_DE_ESPERA:
			await process_frame
		root.get_texture().get_image().save_png("%s/resumo_%dx%d.png" % [saida, tam.x, tam.y])
		tela.queue_free()
		await process_frame
	quit(0)


func _dados_exemplo() -> Estatisticas:
	var est := Estatisticas.new()
	for r in [E.ResultadoSaque.ACE, E.ResultadoSaque.EM_JOGO, E.ResultadoSaque.ERRO,
			E.ResultadoSaque.EM_JOGO, E.ResultadoSaque.EM_JOGO, E.ResultadoSaque.ACE]:
		est.registrar_saque(JOGADOR, r)
	for n in ["A", "B", "C", "C", "B", "ERRO", "C", "B"]:
		est.registrar_recepcao(JOGADOR, n)
	est.registrar_levantamento(JOGADOR, E.DestinoLevantamento.ESQUERDA, true)
	est.registrar_levantamento(JOGADOR, E.DestinoLevantamento.FUNDO, false, true)
	for r in [E.ResultadoAtaque.PONTO, E.ResultadoAtaque.PONTO, E.ResultadoAtaque.ERRO_FORA,
			E.ResultadoAtaque.EM_JOGO, E.ResultadoAtaque.BLOQUEADO, E.ResultadoAtaque.PONTO]:
		est.registrar_ataque(JOGADOR, r, r == E.ResultadoAtaque.EM_JOGO)
	est.registrar_bloqueio(JOGADOR, E.ResultadoBloqueio.PONTO)
	est.registrar_bloqueio(JOGADOR, E.ResultadoBloqueio.AMORTECIDO)
	est.registrar_bloqueio(JOGADOR, E.ResultadoBloqueio.ERRO_REDE)
	for s in [true, false, true, true, false]:
		est.registrar_defesa(JOGADOR, s, not s)
	for ms in [-60.0, -35.0, -80.0, 10.0]:
		est.registrar_timing(JOGADOR, E.TipoTiming.ATAQUE, ms)
	for ms in [90.0, 120.0, 70.0]:
		est.registrar_timing(JOGADOR, E.TipoTiming.BLOQUEIO, ms)
	for m in [0.6, 1.4, 0.9]:
		est.registrar_posicionamento(JOGADOR, E.MomentoPosicao.RECEPCAO, m)
	est.registrar_posicionamento(JOGADOR, E.MomentoPosicao.DEFESA, 1.8)
	for ok in [true, false, true, true]:
		est.registrar_leitura(JOGADOR, ok, "ombro do atacante")
	_time_exemplo(est, NOSSO.slice(1), 2)
	_time_exemplo(est, DELES, 1)
	return est


func _time_exemplo(est: Estatisticas, ids: Array, pontos: int) -> void:
	for id in ids:
		est.registrar_saque(id, E.ResultadoSaque.EM_JOGO)
		est.registrar_recepcao(id, "B")
		for i in pontos:
			est.registrar_ataque(id, E.ResultadoAtaque.PONTO)
		est.registrar_ataque(id, E.ResultadoAtaque.ERRO_REDE)
	est.registrar_bloqueio(ids[0], E.ResultadoBloqueio.PONTO)
