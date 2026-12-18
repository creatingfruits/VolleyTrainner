## Testes das jogadas criativas dos bots: altura do levantamento, bola de segunda, combinação
## (isca), bola de fundo, finta/força/efeito do ataque e levantamento de costas.
## Cada teste força uma jogada pela configuração (chance 1) e confere nos contadores do cérebro
## e no rally simulado que ela acontece sem quebrar as regras (no máximo 3 toques).
extends CasoTeste

const RALLIES := 14

static var _cache: Dictionary = {}

var form: Formacao4x4 = load("res://data/formacao_4x4.tres")


func _cfg(nivel: String) -> ConfigBot:
	return (load("res://data/bot_%s.tres" % nivel) as ConfigBot).duplicate()


## Roda 'RALLIES' rallies completos com saque e soma os contadores dos cérebros.
## Também confere, a cada ataque, que as opções do atacante foram zeradas e (bola de fundo)
## onde o atacante decolou.
func _rodar(chave: String, cfg: ConfigBot) -> Dictionary:
	if _cache.has(chave):
		return _cache[chave]
	var r := {"contadores": {}, "toques": 0, "max_toques": 0, "opcoes_sobrando": 0,
		"fundo_ok": 0, "fundo_total": 0}
	var ordem := [2, 3, 1, 0, 6, 7, 5, 4]
	var linha: float = (load("res://data/quadra_oficial.tres") as ConfigQuadra).linha_ataque
	for s in RALLIES:
		var sim := SimuladorRally.new(cfg, cfg, form, s + 31)
		sim.variar_atletas()
		sim.comecar_saque(ordem[s % ordem.size()])
		for _i in 360:
			sim.passo()
		sim.autorizar_saque()
		var n := 0
		var fundo_antes := {}
		for _k in int(15.0 / SimuladorRally.DT):
			sim.passo()
			if sim.toques.size() > n:
				n = sim.toques.size()
				var t: SimuladorRally.Toque = sim.toques[n - 1]
				var c: CerebroBot = sim.cerebros[t.atleta.id_jogador]
				if t.acao == Atleta.Acao.ATAQUE or t.acao == Atleta.Acao.TOQUE:
					if c.opcoes_ataque != null and c._plano != CerebroBot.Plano.LEVANTAR:
						r["opcoes_sobrando"] += 1
				var f := int(c.contadores.get("ataque_fundo", 0))
				if f > int(fundo_antes.get(t.atleta.id_jogador, 0)):
					fundo_antes[t.atleta.id_jogador] = f
					r["fundo_total"] += 1
					var z := 0.0
					for sj in sim.saltos:
						if sj[0] == t.atleta and sj[1] <= t.tempo:
							z = absf(sj[3].z)
					if z >= linha - 0.05:
						r["fundo_ok"] += 1
			if sim.fim:
				break
		r["toques"] += sim.toques.size()
		r["max_toques"] = maxi(r["max_toques"], sim.max_toques_seguidos)
		for c in sim.cerebros:
			if c == null:
				continue
			for k in c.contadores:
				r["contadores"][k] = int(r["contadores"].get(k, 0)) + int(c.contadores[k])
		sim.liberar()
	_cache[chave] = r
	return r


func _n(r: Dictionary, jogada: String) -> int:
	return int(r["contadores"].get(jogada, 0))


## Desliga as jogadas criativas para isolar a que está sendo testada.
func _base() -> ConfigBot:
	var c := _cfg("avancado")
	c.chance_segunda = 0.0
	c.chance_combinacao = 0.0
	c.peso_jogada_meia = 0.0
	c.peso_jogada_tempo = 0.0
	c.chance_isca_no_tempo = 0.0
	c.chance_finta = 0.0
	c.peso_bola_fundo = 0.0
	c.chance_decisao_tardia = 0.0
	c.chance_levantar_enganando = 0.0
	c.chance_efeito_lado = 0.0
	c.chance_efeito_baixo = 0.0
	c.chance_morder_isca = 0.0
	c.peso_forca_suave = 0.0
	c.peso_forca_media = 0.0
	return c


func test_configs_criativas_nos_tres_niveis() -> void:
	for nivel in ["iniciante", "intermediario", "avancado"]:
		var c := _cfg(nivel)
		verificar(c.apice_rapida < c.apice_media and c.apice_media < c.apice_alta, "%s: ápices rápida < média < alta" % nivel)
	var ini := _cfg("iniciante")
	var ava := _cfg("avancado")
	verificar(ini.chance_segunda < ava.chance_segunda and ini.chance_combinacao < ava.chance_combinacao,
		"iniciante é menos criativo que o avançado")
	verificar(ava.peso_bola_fundo > 0.0 and ava.chance_finta > 0.0, "avançado usa bola de fundo e finta")


func test_altura_rapida_e_alta_do_levantamento() -> void:
	var c := _base()
	c.peso_altura_rapida = 1.0
	c.peso_altura_media = 0.0
	c.peso_altura_alta = 0.0
	c.distancia_max_levantamento_rapido = 9.0
	var r := _rodar("rapida", c)
	verificar(_n(r, "levantamento_rapido") >= 3, "levantamentos rápidos acontecem (%d)" % _n(r, "levantamento_rapido"))
	verificar(r["max_toques"] <= 3, "no máximo 3 toques com bola rápida")
	var c2 := _base()
	c2.peso_altura_rapida = 0.0
	c2.peso_altura_media = 0.0
	c2.peso_altura_alta = 1.0
	var r2 := _rodar("alta", c2)
	verificar(_n(r2, "levantamento_alto") >= 3, "levantamentos altos acontecem (%d)" % _n(r2, "levantamento_alto"))
	verificar(_n(r2, "levantamento_rapido") == 0, "sem bola rápida quando o peso é zero")


func test_bola_de_segunda() -> void:
	var c := _base()
	c.chance_segunda = 1.0
	c.qualidade_minima_segunda = 0.0
	c.distancia_max_segunda = 6.0
	var r := _rodar("segunda", c)
	verificar(_n(r, "segunda") >= 3, "bola de segunda acontece (%d)" % _n(r, "segunda"))
	verificar(r["max_toques"] <= 3, "bola de segunda não quebra a regra de 3 toques")
	verificar(r["toques"] / float(RALLIES) >= 3.0, "rallies com segunda continuam longos (%.1f toques)" % (r["toques"] / float(RALLIES)))


func test_combinacao_com_isca() -> void:
	var c := _base()
	c.chance_combinacao = 1.0
	c.distancia_max_isca = 9.0
	var r := _rodar("combinacao", c)
	verificar(_n(r, "combinacao") >= 3, "combinações planejadas (%d)" % _n(r, "combinacao"))
	verificar(_n(r, "isca") >= 2, "o outro ponta salta de isca (%d)" % _n(r, "isca"))
	verificar(r["max_toques"] <= 3, "isca não vira toque extra")
	var c2 := c.duplicate() as ConfigBot
	c2.chance_morder_isca = 1.0
	var r2 := _rodar("morde", c2)
	verificar(_n(r2, "mordeu_isca") >= 1, "o bloqueio adversário às vezes morde a isca (%d)" % _n(r2, "mordeu_isca"))


func test_bola_de_fundo_decola_atras_da_linha() -> void:
	var c := _base()
	c.peso_bola_fundo = 5.0
	c.peso_levantar_ponta_esquerda = 0.0
	c.peso_levantar_ponta_direita = 0.0
	var r := _rodar("fundo", c)
	verificar(_n(r, "levantamento_fundo") >= 3, "levantamentos de fundo (%d)" % _n(r, "levantamento_fundo"))
	verificar(r["fundo_total"] >= 2, "a bola de fundo é atacada (%d)" % r["fundo_total"])
	verificar_igual(r["fundo_ok"], r["fundo_total"], "atacante de fundo decola atrás da linha de 3 m")
	verificar(r["max_toques"] <= 3, "no máximo 3 toques com bola de fundo")


func test_finta_forca_e_efeito_do_ataque() -> void:
	var c := _base()
	c.chance_finta = 1.0
	c.peso_largada = 3.0
	c.peso_forca_suave = 1.0
	c.peso_forca_media = 1.0
	c.chance_efeito_lado = 1.0
	c.chance_efeito_baixo = 0.5
	c.peso_forca_forte = 0.0
	var r := _rodar("opcoes", c)
	verificar(_n(r, "finta") >= 2, "fintas acontecem (%d)" % _n(r, "finta"))
	verificar(_n(r, "forca_suave") + _n(r, "forca_média") >= 2, "ataques com força suave/média acontecem")
	verificar(_n(r, "efeito_baixo") + _n(r, "efeito_esq") + _n(r, "efeito_dir") >= 2, "ataques com efeito acontecem")
	verificar_igual(r["opcoes_sobrando"], 0, "opções de ataque voltam ao padrão depois do contato")


func test_levantar_de_costas_enganando() -> void:
	var c := _base()
	c.chance_levantar_enganando = 1.0
	var r := _rodar("costas", c)
	verificar(_n(r, "levantamento_de_costas") >= 3, "levantador também levanta de costas (%d)" % _n(r, "levantamento_de_costas"))


func test_partida_criativa_completa_equilibrada() -> void:
	var r := _rodar("avancado_normal", _cfg("avancado"))
	verificar(r["toques"] / float(RALLIES) >= 5.0, "rallies dos bots avançados seguem longos (%.1f toques)" % (r["toques"] / float(RALLIES)))
	verificar(r["max_toques"] <= 3, "no máximo 3 toques seguidos")
	verificar(_n(r, "ataque") >= 10, "há ataques (%d)" % _n(r, "ataque"))
