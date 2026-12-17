## Acha o ponto mais fraco do jogador com regras simples e explicáveis:
## cada fundamento ganha uma nota = valor / meta (1,0 = bateu a meta).
## Só entram fundamentos com lances suficientes; vence a menor nota abaixo de 1.
class_name DiagnosticoEstatisticas
extends RefCounted

## Nomes dos treinos (modos da especificação).
const TREINO_RECEPCAO := "Recepção de saque"
const TREINO_DEFESA := "Defesa e leitura de ataque"
const TREINO_LEVANTAMENTO := "Levantamento"
const TREINO_BLOQUEIO := "Bloqueio"
const TREINO_ATAQUE := "Ataque"
const TREINO_POSICIONAMENTO := "Rotação e posicionamento"
const TREINO_SAQUE := "Partida 4x4 (foco no saque)"
const TREINO_GERAL := "Partida 4x4 em dificuldade maior"


static func ponto_mais_fraco(r: Dictionary, cfg: ConfigEstatisticas) -> Dictionary:
	var avaliados := avaliar(r, cfg)
	if avaliados.is_empty():
		return _resultado("", 0.0, "Poucos lances para avaliar — jogue uma partida mais longa.",
			TREINO_GERAL)
	var pior: Dictionary = avaliados[0]
	for a in avaliados:
		if a["nota"] < pior["nota"]:
			pior = a
	if pior["nota"] >= 1.0:
		return _resultado("", pior["nota"], "Você bateu todas as metas. Suba a dificuldade!",
			TREINO_GERAL)
	return pior


## Lista de {fundamento, nota, texto, treino_sugerido} dos fundamentos com dados suficientes.
static func avaliar(r: Dictionary, cfg: ConfigEstatisticas) -> Array:
	var lista: Array = []
	var minimo := cfg.minimo_lances
	var rec: Dictionary = r["recepcao"]
	if rec["total"] >= minimo:
		lista.append(_resultado("recepcao", _maior_melhor(rec["media"], cfg.meta_recepcao_media, cfg),
			"Sua recepção ficou com média %s (meta %s)" % [Metricas.formatar(rec["media"]),
			Metricas.formatar(cfg.meta_recepcao_media)], TREINO_RECEPCAO))
	var saq: Dictionary = r["saque"]
	if saq["tentativas"] >= minimo:
		lista.append(_resultado("saque", _menor_melhor(saq["taxa_erro"], cfg.meta_saque_erro_max, cfg),
			"Você errou %s dos saques (meta: até %s)" % [Metricas.porcentagem(saq["taxa_erro"]),
			Metricas.porcentagem(cfg.meta_saque_erro_max)], TREINO_SAQUE))
	var atq: Dictionary = r["ataque"]
	if atq["tentativas"] >= minimo:
		lista.append(_resultado("ataque", _maior_melhor(atq["aproveitamento"],
			cfg.meta_ataque_aproveitamento, cfg),
			"Seu ataque virou ponto em %s das bolas (meta %s)" % [
			Metricas.porcentagem(atq["aproveitamento"]),
			Metricas.porcentagem(cfg.meta_ataque_aproveitamento)], TREINO_ATAQUE))
	var lev: Dictionary = r["levantamento"]
	if lev["tentativas"] >= minimo:
		lista.append(_resultado("levantamento", _maior_melhor(lev["virou_ataque"],
			cfg.meta_levantamento_virou_ataque, cfg),
			"Só %s dos seus levantamentos viraram ataque (meta %s)" % [
			Metricas.porcentagem(lev["virou_ataque"]),
			Metricas.porcentagem(cfg.meta_levantamento_virou_ataque)], TREINO_LEVANTAMENTO))
	var dfs: Dictionary = r["defesa"]
	if dfs["tentadas"] >= minimo:
		lista.append(_resultado("defesa", _maior_melhor(dfs["aproveitamento"],
			cfg.meta_defesa_sucesso, cfg),
			"Você defendeu %s das bolas atacadas (meta %s)" % [
			Metricas.porcentagem(dfs["aproveitamento"]), Metricas.porcentagem(cfg.meta_defesa_sucesso)],
			TREINO_DEFESA))
	_avaliar_timing(lista, r["timing"], "ataque", TREINO_ATAQUE, cfg)
	_avaliar_timing(lista, r["timing"], "bloqueio", TREINO_BLOQUEIO, cfg)
	var pos: Dictionary = r["posicionamento"]["geral"]
	if pos["n"] >= minimo:
		lista.append(_resultado("posicionamento", _menor_melhor(pos["media_m"],
			cfg.meta_posicionamento_m, cfg),
			"Você ficou em média %s m longe da posição ideal (meta: até %s m)" % [
			Metricas.formatar(pos["media_m"]), Metricas.formatar(cfg.meta_posicionamento_m)],
			TREINO_POSICIONAMENTO))
	var lei: Dictionary = r["leitura"]
	if lei["total"] >= minimo:
		lista.append(_resultado("leitura", _maior_melhor(lei["aproveitamento"],
			cfg.meta_leitura_acerto, cfg),
			"Você leu certo a direção de %s dos ataques (meta %s)" % [
			Metricas.porcentagem(lei["aproveitamento"]), Metricas.porcentagem(cfg.meta_leitura_acerto)],
			TREINO_DEFESA))
	return lista


## Timing: usa o tamanho do erro médio (cedo ou atrasado) contra a meta em ms.
static func _avaliar_timing(lista: Array, t: Dictionary, nome: String, treino: String,
		cfg: ConfigEstatisticas) -> void:
	var dados: Dictionary = t[nome]
	if dados["n"] < cfg.minimo_lances:
		return
	var m: float = dados["media_ms"]
	lista.append(_resultado("timing_" + nome, _menor_melhor(absf(m), cfg.meta_timing_ms, cfg),
		"Seu salto de %s saiu em média %s (meta: até %d ms)" % [nome, texto_timing(m, cfg),
		roundi(cfg.meta_timing_ms)], treino))


## "35 ms cedo", "60 ms atrasado" ou "no tempo".
static func texto_timing(media_ms: float, cfg: ConfigEstatisticas) -> String:
	if absf(media_ms) <= cfg.timing_no_tempo_ms:
		return "no tempo"
	return "%d ms %s" % [roundi(absf(media_ms)), "cedo" if media_ms < 0.0 else "atrasado"]


static func _maior_melhor(valor: float, meta: float, cfg: ConfigEstatisticas) -> float:
	return minf(valor / meta, cfg.nota_teto) if meta > 0.0 else cfg.nota_teto


static func _menor_melhor(valor: float, meta: float, cfg: ConfigEstatisticas) -> float:
	return minf(meta / valor, cfg.nota_teto) if valor > 0.0 else cfg.nota_teto


static func _resultado(fundamento: String, nota: float, texto: String, treino: String) -> Dictionary:
	var completo := texto
	if fundamento != "":
		completo = "%s — treine %s." % [texto, treino]
	return {"fundamento": fundamento, "nota": nota, "texto": completo, "treino_sugerido": treino}
