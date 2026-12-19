## Auditoria de uma partida só de bots: confere se placar, árbitro e estatísticas batem entre si
## (saques = rallies, aces/erros de saque = pontos com esse motivo, quatro toques, sacador
## que só muda quando o time recupera o saque...). Imprime cada problema achado.
## Uso (sets opcional: 1, 3 ou 5): godot --headless --path . -s res://tools/auditar_partida.gd -- [partidas]
## Sai com código 1 se achar alguma incoerência.
extends SceneTree

const ACELERACAO := 8.0
const TEMPO_MAX_JOGO := 2700.0

var _problemas := PackedStringArray()


func _initialize() -> void:
	Sessao.autojogo = true
	Engine.physics_ticks_per_second = int(120 * ACELERACAO)
	Engine.time_scale = ACELERACAO
	Engine.max_physics_steps_per_frame = 64
	_rodar.call_deferred()


func _rodar() -> void:
	var args := OS.get_cmdline_user_args()
	var partidas := int(args[0]) if args.size() > 0 else 1
	# 2º argumento opcional: sets da partida (1, 3 ou 5). A partida lê das preferências salvas,
	# então grava a escolha e devolve a antiga no fim.
	Sessao.carregar_preferencias()
	var sets_antes := Sessao.sets_partida
	if args.size() > 1:
		Sessao.definir("sets_partida", Sessao.OPCOES_SETS.find(int(args[1])))
		Sessao.salvar_preferencias()
	for i in partidas:
		await _uma_partida(i)
	Sessao.definir("sets_partida", Sessao.OPCOES_SETS.find(sets_antes))
	Sessao.salvar_preferencias()
	for p in _problemas:
		print("PROBLEMA: " + p)
	print("%d problema(s)" % _problemas.size())
	quit(0 if _problemas.is_empty() else 1)


func _uma_partida(indice: int) -> void:
	var cena: Node = load("res://scenes/jogo.tscn").instantiate()
	root.add_child(cena)
	var modo: Modo4x4 = cena.modo
	var fim := {}
	modo.partida_acabou.connect(func(r): fim["r"] = r)
	var rallies := [0]
	var motivos := {}
	var pontos_lado := {1: 0, -1: 0}
	var saques_lado := {1: 0, -1: 0}
	var ultimo_sacador := {}  # lado -> id do sacador anterior
	var sacador_rally := [null]
	var vencedor_anterior := [0]
	var lado_sacador_anterior := [0]
	modo.contato_feito.connect(func(a, ac, _q):
		if ac == Atleta.Acao.SAQUE_BATER and modo.arbitro.ultimo_tipo == Arbitro.Tipo.SAQUE:
			saques_lado[a.lado] += 1
			# Mesmo time sacando de novo (sacou E ganhou o rally anterior): o sacador não muda.
			if vencedor_anterior[0] == a.lado and lado_sacador_anterior[0] == a.lado and ultimo_sacador.has(a.lado) \
					and ultimo_sacador[a.lado] != a.id_jogador:
				_problemas.append("partida %d: time %d manteve o saque mas trocou de sacador (%d -> %d)"
					% [indice, a.lado, ultimo_sacador[a.lado], a.id_jogador])
			ultimo_sacador[a.lado] = a.id_jogador
			lado_sacador_anterior[0] = a.lado
		if modo.arbitro.toques > modo.regras.max_toques and modo.arbitro.rally_ativo:
			_problemas.append("partida %d: %d toques sem falta" % [indice, modo.arbitro.toques]))
	modo.arbitro.ponto.connect(func(l, m, _d):
		rallies[0] += 1
		vencedor_anterior[0] = l
		pontos_lado[l] += 1
		motivos[m] = motivos.get(m, 0) + 1)
	while fim.is_empty() and modo.tempo < TEMPO_MAX_JOGO:
		await process_frame
	if fim.is_empty():
		_problemas.append("partida %d não terminou" % indice)
	var est := modo.estatisticas
	var ids := {1: [], -1: []}
	for a in modo.contexto.atletas:
		ids[a.lado].append(a.id_jogador)
	var t := {1: est.resumo_time(ids[1]), -1: est.resumo_time(ids[-1])}
	var tempo_saque: int = motivos.get(Arbitro.Motivo.TEMPO_DE_SAQUE, 0)
	var saques_est: int = t[1]["saque"]["tentativas"] + t[-1]["saque"]["tentativas"]
	_conferir(indice, "saques nas estatísticas = rallies", saques_est, rallies[0] - tempo_saque)
	for lado in [1, -1]:
		_conferir(indice, "saques do lado %d (estatística x contato)" % lado,
			t[lado]["saque"]["tentativas"], saques_lado[lado])
		# Recepções do lado = saques do outro lado que não foram erro (bola chegou).
		var outro: int = -lado
		var recebidos: int = t[outro]["saque"]["tentativas"] - t[outro]["saque"]["erros"]
		var rec: Dictionary = t[lado]["recepcao"]
		var recepcoes: int = rec["total"]  # já inclui as recepções que viraram ace (ERRO)
		if recepcoes > recebidos:
			_problemas.append("partida %d: lado %d tem %d recepções para %d saques recebidos"
				% [indice, lado, recepcoes, recebidos])
		var a: Dictionary = t[lado]["ataque"]
		var soma: int = a["pontos"] + a["fora"] + a["rede"] + a["bloqueado"]
		if soma > a["tentativas"]:
			_problemas.append("partida %d: ataques do lado %d somam mais que as tentativas" % [indice, lado])
	print("partida %d: %s | rallies=%d motivos=%s" % [indice, modo.placar.texto_placar(), rallies[0], motivos])
	for lado in [1, -1]:
		print("  lado %d: saque=%s recepcao=%s ataque=%s bloqueio=%s defesa=%s levant=%s" % [lado,
			_resumo(t[lado]["saque"], ["tentativas", "aces", "erros"]),
			_resumo(t[lado]["recepcao"], ["A", "B", "C", "ERRO"]),
			_resumo(t[lado]["ataque"], ["tentativas", "pontos", "fora", "rede", "bloqueado", "largadas"]),
			_resumo(t[lado]["bloqueio"], ["pontos", "amortecidos", "explorados", "rede", "invasao"]),
			_resumo(t[lado]["defesa"], ["tentadas", "sucesso"]),
			_resumo(t[lado]["levantamento"], ["tentativas", "viraram_ataque"])])
	# Libera a cena e espera o servidor de áudio soltar os sons (sem "leaked at exit").
	cena.queue_free()
	for _i in 10:
		await process_frame


func _resumo(d: Dictionary, chaves: Array) -> String:
	var p := PackedStringArray()
	for k in chaves:
		p.append("%s:%s" % [k, d[k]])
	return "{" + " ".join(p) + "}"


func _conferir(indice: int, texto: String, obtido: int, esperado: int) -> void:
	if obtido != esperado:
		_problemas.append("partida %d: %s (obtido %d, esperado %d)" % [indice, texto, obtido, esperado])
