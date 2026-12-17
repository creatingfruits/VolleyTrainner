## Testes das estatísticas por fundamento, do ponto mais fraco e do histórico local.
extends CasoTeste

const E := preload("res://scripts/rules/estatisticas.gd")
const CAMINHO_TESTE := "user://teste_historico.json"
const TOL := 0.0001


func test_saque_eficiencia() -> void:
	var e := Estatisticas.new()
	for r in [E.ResultadoSaque.ACE, E.ResultadoSaque.ACE, E.ResultadoSaque.ERRO, E.ResultadoSaque.EM_JOGO]:
		e.registrar_saque(1, r)
	var s: Dictionary = e.resumo_jogador(1)["saque"]
	verificar_igual([s["tentativas"], s["aces"], s["erros"]], [4, 2, 1], "contagem do saque")
	verificar_perto(s["eficiencia"], 0.25, TOL, "(2 − 1) / 4")


func test_recepcao_media_ponderada() -> void:
	var e := Estatisticas.new()
	for n in ["A", "A", "B", "C", "ERRO", "X"]:
		e.registrar_recepcao(1, n)
	var r: Dictionary = e.resumo_jogador(1)["recepcao"]
	verificar_igual(r["total"], 5, "X é ignorado")
	verificar_perto(r["media"], (3 + 3 + 2 + 1 + 0) / 5.0, TOL, "média ponderada")
	verificar_perto(r["perfeita"], 0.4, TOL, "% perfeita")
	verificar_igual(e.resumo()[1]["recepcoes"], {"A": 2, "B": 1, "C": 1}, "contador antigo sem ERRO")


func test_ataque_aproveitamento_e_eficiencia() -> void:
	var e := Estatisticas.new()
	e.registrar_ataque(2, E.ResultadoAtaque.PONTO)
	e.registrar_ataque(2, E.ResultadoAtaque.PONTO, true)
	e.registrar_ataque(2, E.ResultadoAtaque.ERRO_FORA)
	e.registrar_ataque(2, E.ResultadoAtaque.BLOQUEADO)
	e.registrar_ataque(2, E.ResultadoAtaque.EM_JOGO)
	var a: Dictionary = e.resumo_jogador(2)["ataque"]
	verificar_igual([a["pontos"], a["erros"], a["largadas"], a["bloqueado"]], [2, 2, 1, 1], "contagem")
	verificar_perto(a["aproveitamento"], 0.4, TOL, "2 / 5")
	verificar_perto(a["eficiencia"], 0.0, TOL, "(2 − 2) / 5")


func test_levantamento_bloqueio_defesa() -> void:
	var e := Estatisticas.new()
	e.registrar_levantamento(3, E.DestinoLevantamento.ESQUERDA, true)
	e.registrar_levantamento(3, E.DestinoLevantamento.FUNDO, false, true)
	e.registrar_bloqueio(3, E.ResultadoBloqueio.PONTO)
	e.registrar_bloqueio(3, E.ResultadoBloqueio.AMORTECIDO)
	e.registrar_bloqueio(3, E.ResultadoBloqueio.ERRO_INVASAO)
	e.registrar_defesa(3, true, true)
	e.registrar_defesa(3, false)
	var r := e.resumo_jogador(3)
	verificar_perto(r["levantamento"]["virou_ataque"], 0.5, TOL, "1 de 2 virou ataque")
	verificar_igual(r["levantamento"]["destinos"]["fundo"], 1, "distribuição")
	verificar_igual(r["levantamento"]["faltas"], 1, "condução/dois toques")
	verificar_igual([r["bloqueio"]["pontos"], r["bloqueio"]["toques"], r["bloqueio"]["erros"]], [1, 2, 1],
		"bloqueio")
	verificar_igual([r["defesa"]["sucesso"], r["defesa"]["peixinhos"]], [1, 1], "defesa")
	verificar_perto(r["defesa"]["aproveitamento"], 0.5, TOL, "defesa %")


func test_timing_media_e_desvio() -> void:
	var e := Estatisticas.new()
	for ms in [-60.0, -20.0, 20.0, 60.0]:
		e.registrar_timing(0, E.TipoTiming.ATAQUE, ms)
	e.registrar_timing(0, E.TipoTiming.BLOQUEIO, 100.0)
	var t: Dictionary = e.resumo_jogador(0)["timing"]
	verificar_perto(t["ataque"]["media_ms"], 0.0, TOL, "média do ataque")
	verificar_perto(t["ataque"]["desvio_ms"], sqrt(2000.0), TOL, "desvio populacional")
	verificar_igual(t["geral"]["n"], 5, "geral junta ataque e bloqueio")
	verificar_perto(t["geral"]["media_ms"], 20.0, TOL, "média geral")
	var cfg := ConfigEstatisticas.new()
	verificar_igual(DiagnosticoEstatisticas.texto_timing(-75.0, cfg), "75 ms cedo", "cedo")
	verificar_igual(DiagnosticoEstatisticas.texto_timing(90.0, cfg), "90 ms atrasado", "atrasado")
	verificar_igual(DiagnosticoEstatisticas.texto_timing(10.0, cfg), "no tempo", "no tempo")


func test_contato_posicionamento_leitura() -> void:
	var e := Estatisticas.new()
	for q in [0.9, 0.6, 0.4, 0.1]:
		e.registrar_qualidade_contato(0, q)
	e.registrar_posicionamento(0, E.MomentoPosicao.RECEPCAO, 1.0)
	e.registrar_posicionamento(0, E.MomentoPosicao.DEFESA, 2.0)
	e.registrar_leitura(0, true, "ombro")
	e.registrar_leitura(0, false, "ombro")
	var r := e.resumo_jogador(0)
	verificar_igual(r["contatos"], {"perfeito": 1, "bom": 1, "regular": 1, "ruim": 1}, "níveis")
	verificar_perto(r["posicionamento"]["geral"]["media_m"], 1.5, TOL, "erro médio de posição")
	verificar_perto(r["leitura"]["aproveitamento"], 0.5, TOL, "leitura")
	verificar_igual(r["leitura"]["por_sinal"]["ombro"], {"acertos": 1, "total": 2}, "por sinal")


func test_resumo_time_soma_sem_alterar_jogador() -> void:
	var e := Estatisticas.new()
	e.registrar_ataque(1, E.ResultadoAtaque.PONTO)
	e.registrar_ataque(2, E.ResultadoAtaque.ERRO_REDE)
	e.registrar_timing(1, E.TipoTiming.ATAQUE, 10.0)
	e.registrar_timing(2, E.TipoTiming.ATAQUE, 30.0)
	var t := e.resumo_time([1, 2, 99])
	verificar_igual(t["ataque"]["tentativas"], 2, "soma das tentativas")
	verificar_perto(t["ataque"]["eficiencia"], 0.0, TOL, "eficiência recalculada")
	verificar_perto(t["timing"]["ataque"]["media_ms"], 20.0, TOL, "amostras juntas")
	e.resumo_time([1, 2])
	verificar_igual(e.resumo_jogador(1)["ataque"]["tentativas"], 1, "jogador intacto")


func test_ponto_fraco_recepcao() -> void:
	var e := Estatisticas.new()
	for n in ["C", "C", "B", "C", "ERRO"]:
		e.registrar_recepcao(5, n)
	for i in 4:
		e.registrar_ataque(5, E.ResultadoAtaque.PONTO)
	var pf := e.ponto_mais_fraco(5)
	verificar_igual(pf["fundamento"], "recepcao", "recepção é a pior")
	verificar_igual(pf["treino_sugerido"], DiagnosticoEstatisticas.TREINO_RECEPCAO, "treino")
	verificar(pf["texto"].begins_with("Sua recepção ficou com média 1,0"), "texto: " + pf["texto"])


func test_ponto_fraco_timing_e_sem_dados() -> void:
	var e := Estatisticas.new()
	verificar_igual(e.ponto_mais_fraco(9)["fundamento"], "", "sem lances")
	for ms in [150.0, 120.0, 180.0]:
		e.registrar_timing(9, E.TipoTiming.BLOQUEIO, ms)
	var pf := e.ponto_mais_fraco(9)
	verificar_igual(pf["fundamento"], "timing_bloqueio", "timing do bloqueio")
	verificar(pf["texto"].contains("150 ms atrasado"), "texto: " + pf["texto"])
	verificar_igual(pf["treino_sugerido"], DiagnosticoEstatisticas.TREINO_BLOQUEIO, "treino")


func test_ponto_fraco_todas_metas_batidas() -> void:
	var e := Estatisticas.new()
	for i in 3:
		e.registrar_recepcao(4, "A")
		e.registrar_saque(4, E.ResultadoSaque.EM_JOGO)
	var pf := e.ponto_mais_fraco(4)
	verificar_igual(pf["fundamento"], "", "nenhum fraco")
	verificar_igual(pf["treino_sugerido"], DiagnosticoEstatisticas.TREINO_GERAL, "sugere subir nível")


func test_historico_ida_e_volta() -> void:
	_apagar()
	var h := Historico.new(CAMINHO_TESTE)
	verificar(h.sessoes.is_empty() and not h.estava_corrompido, "sem arquivo começa vazio")
	h.adicionar_sessao({"data": "2026-12-01T10:00:00", "modo": "4x4", "metricas": {"recepcao_media": 1.0}})
	h.adicionar_sessao({"data": "2026-12-01T18:00:00", "modo": "4x4", "metricas": {"recepcao_media": 2.0}})
	h.adicionar_sessao({"data": "2026-12-02T09:00:00", "modo": "4x4", "metricas": {"recepcao_media": 2.5}})
	h.adicionar_sessao({"modo": "4x4", "metricas": {}})
	var lido := Historico.new(CAMINHO_TESTE)
	verificar_igual(lido.sessoes.size(), 4, "4 sessões gravadas")
	verificar(lido.ultimas(1)[0].has("data"), "data automática")
	verificar_igual(lido.ultimas(2)[1]["data"], "2026-12-02T09:00:00", "ordem mais nova primeiro")
	verificar_igual(lido.ultimas(10).size(), 4, "ultimas não passa do total")
	var ev := lido.evolucao_por_dia("recepcao_media")
	verificar_igual(ev.size(), 2, "dois dias com a métrica")
	verificar_igual(ev[0]["dia"], "2026-12-01", "primeiro dia")
	verificar_perto(ev[0]["media"], 1.5, TOL, "média do dia")
	verificar_igual(ev[0]["n"], 2, "sessões do dia")
	_apagar()


func test_historico_corrompido() -> void:
	_apagar()
	var f := FileAccess.open(CAMINHO_TESTE, FileAccess.WRITE)
	f.store_string("{isso não é json")
	f.close()
	var h := Historico.new(CAMINHO_TESTE)
	verificar(h.estava_corrompido, "detecta corrompido")
	verificar(h.sessoes.is_empty(), "começa vazio")
	verificar(FileAccess.file_exists(CAMINHO_TESTE + Historico.SUFIXO_CORROMPIDO), "guarda cópia")
	h.adicionar_sessao({"modo": "4x4"})
	verificar_igual(Historico.new(CAMINHO_TESTE).sessoes.size(), 1, "volta a gravar normalmente")
	_apagar()


func test_sessao_de_resumo() -> void:
	var e := Estatisticas.new()
	e.registrar_recepcao(0, "A")
	var s := Historico.sessao_de(e.resumo_jogador(0), "4x4", "Líbero", "Iniciante", "15 x 10", true)
	verificar_perto(s["metricas"]["recepcao_media"], 3.0, TOL, "métrica da recepção")
	verificar(not s["metricas"].has("ataque_aproveitamento"), "sem ataque não grava 0")


func _apagar() -> void:
	for c in [CAMINHO_TESTE, CAMINHO_TESTE + Historico.SUFIXO_CORROMPIDO]:
		if FileAccess.file_exists(c):
			DirAccess.remove_absolute(c)
