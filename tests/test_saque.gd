## Testes dos tipos de saque (por baixo, flutuante, viagem): força na zona ideal,
## força demais/de menos, velocidades, giro da viagem e prévia da trajetória.
extends CasoTeste

const SAQUES := 50
const SEMENTE := 11
## Margem (m) dos alvos até as linhas e faixa de profundidade dos alvos (lado z < 0).
const MARGEM_ALVO := 1.2
const Z_ALVO := Vector2(2.5, 7.8)
## Saques com força extrema e de velocidade (menos repetições: cada saque resolve a mira).
const SAQUES_EXTREMOS := 30
## Alvos no fundo da quadra (onde o saque sai com a velocidade toda).
const Z_ALVO_FUNDO := Vector2(6.5, 7.8)

var cb: ConfigBola = load("res://data/bola_oficial.tres")
var cq: ConfigQuadra = load("res://data/quadra_oficial.tres")
var cc: ConfigContato = load("res://data/contato_padrao.tres")


func _sacador() -> Atleta:
	var a := Atleta.new()
	a.config = ConfigAtleta.new()
	a.lado = 1
	a._ready()
	a.teleportar(Vector3(0, 0, cq.meio_comprimento() + 1.0))
	a.yaw = 0.0
	return a


## Saca 'n' vezes com força sorteada na faixa; devolve {dentro, fora, rede, vel}.
func _sacar_varios(tipo: int, forca_min: float, forca_max: float, n := SAQUES, z_alvo := Z_ALVO) -> Dictionary:
	var a := _sacador()
	var contato := Contato.new(cc, cb, cq, SEMENTE)
	var rng := RandomNumberGenerator.new()
	rng.seed = SEMENTE
	var fis := FisicaBola.new(cb, cq)
	var res := Contato.Resultado.new()
	var hw := cq.meia_largura()
	var c := {"dentro": 0, "fora": 0, "rede": 0, "vel": 0.0}
	for i in n:
		a.teleportar(Vector3(rng.randf_range(-3.0, 3.0), 0, cq.meio_comprimento() + 1.0))
		var alvo := Vector3(rng.randf_range(-hw + MARGEM_ALVO, hw - MARGEM_ALVO), 0,
			-rng.randf_range(z_alvo.x, z_alvo.y))
		contato.saque_humano(a, fis, tipo, alvo, rng.randf_range(forca_min, forca_max), res)
		c["vel"] += res.velocidade.length() / n
		var q: Dictionary = fis.prever_queda()
		var p: Vector3 = q["ponto"]
		var na_quadra := absf(p.x) <= hw and p.z <= 0.0 and p.z >= -cq.meio_comprimento()
		if q["tocou_rede"] or not q["cruzou_rede"]:
			c["rede"] += 1
		elif q["cruzou_dentro"] and na_quadra:
			c["dentro"] += 1
		else:
			c["fora"] += 1
	a.free()
	return c


## Zona ideal: ≥ 90% dentro. Força 1: bem mais bolas fora. Força 0,2: bem mais na rede.
func test_forca_na_zona_forte_e_fraca() -> void:
	for tipo in TipoSaque.quantidade():
		var z := Contato.zona_ideal(tipo)
		var nome := Contato.nome(tipo)
		var ideal := _sacar_varios(tipo, z.x, z.y)
		verificar(ideal["dentro"] >= SAQUES * 0.9, "%s na zona ideal: %d/%d dentro (%s)" % [nome, ideal["dentro"], SAQUES, ideal])
		var forte := _sacar_varios(tipo, 1.0, 1.0, SAQUES_EXTREMOS)
		var fora_ideal: float = float(ideal["fora"]) / SAQUES
		verificar(float(forte["fora"]) / SAQUES_EXTREMOS >= fora_ideal + 0.2,
			"%s força 1: mais bolas fora (%s x %s)" % [nome, forte, ideal])
		var fraco := _sacar_varios(tipo, 0.2, 0.2, SAQUES_EXTREMOS)
		var rede_ideal: float = float(ideal["rede"]) / SAQUES
		verificar(float(fraco["rede"]) / SAQUES_EXTREMOS >= rede_ideal + 0.3,
			"%s força 0,2: mais bolas na rede (%s x %s)" % [nome, fraco, ideal])


## Velocidade de saída (m/s) nos saques fundos com força na zona ideal.
func test_faixas_de_velocidade() -> void:
	var faixas := {
		TipoSaque.Tipo.POR_BAIXO: Vector2(11.0, 18.0),
		TipoSaque.Tipo.FLUTUANTE: Vector2(15.0, 20.0),
		TipoSaque.Tipo.VIAGEM: Vector2(19.0, 26.0),
	}
	var anterior := 0.0
	for tipo in TipoSaque.quantidade():
		var z := Contato.zona_ideal(tipo)
		var v: float = _sacar_varios(tipo, z.x, z.y, SAQUES_EXTREMOS, Z_ALVO_FUNDO)["vel"]
		var f: Vector2 = faixas[tipo]
		verificar(v >= f.x and v <= f.y, "%s: velocidade média %.1f m/s fora de %s" % [Contato.nome(tipo), v, f])
		verificar(v > anterior, "%s é mais rápido que o tipo anterior" % Contato.nome(tipo))
		anterior = v
		verificar(Contato.velocidade_kmh(tipo, 1.0) > Contato.velocidade_kmh(tipo, 0.0), "km/h cresce com a força")


func test_viagem_tem_giro_e_cai_mais() -> void:
	var a := _sacador()
	var contato := Contato.new(cc, cb, cq, SEMENTE)
	var fis := FisicaBola.new(cb, cq)
	var res := Contato.Resultado.new()
	contato.saque_humano(a, fis, TipoSaque.Tipo.VIAGEM, Vector3(0, 0, -6), 0.75, res)
	verificar(res.giro.length() > 0.0, "viagem sai com giro")
	# Mesma velocidade inicial, com e sem o giro: o topspin faz a bola cair antes.
	var com_giro := FisicaBola.new(cb, cq)
	com_giro.lancar(fis.posicao, res.velocidade, res.giro)
	var sem_giro := FisicaBola.new(cb, cq)
	sem_giro.lancar(fis.posicao, res.velocidade, Vector3.ZERO)
	var zc: float = com_giro.prever_queda()["ponto"].z
	var zs: float = sem_giro.prever_queda()["ponto"].z
	verificar(zc > zs + 1.0, "topspin encurta a queda (%.1f x %.1f)" % [zc, zs])
	contato.saque_humano(a, fis, TipoSaque.Tipo.FLUTUANTE, Vector3(0, 0, -6), 0.7, res)
	verificar(res.giro.length() == 0.0, "flutuante sai sem giro")
	a.free()


func test_previa_comeca_na_origem_e_passa_a_rede() -> void:
	var a := _sacador()
	for tipo in TipoSaque.quantidade():
		var origem := Contato.ponto_contato_saque(tipo, a)
		var pts := Contato.prever_trajetoria(cb, cq, origem, Vector3(1.5, 0, -6), tipo, Contato.zona_ideal(tipo).x + 0.05)
		verificar(pts.size() > 5, "prévia tem pontos")
		verificar(pts[0].is_equal_approx(origem), "primeiro ponto = origem")
		var passou := false
		for i in range(1, pts.size()):
			if pts[i - 1].z > 0.0 and pts[i].z <= 0.0:
				var y := lerpf(pts[i - 1].y, pts[i].y, pts[i - 1].z / (pts[i - 1].z - pts[i].z))
				passou = y > cq.altura_rede
		verificar(passou, "%s: prévia passa por cima da rede" % Contato.nome(tipo))
	a.free()


## Fluxo em dois passos: lança, espera a bola descer até a altura de contato e bate.
func test_lancamento_e_batida_no_tempo_certo() -> void:
	var dt := cb.dt_fisica
	for tipo in TipoSaque.quantidade():
		var a := _sacador()
		var contato := Contato.new(cc, cb, cq, SEMENTE)
		var fis := FisicaBola.new(cb, cq)
		var res := Contato.Resultado.new()
		var t_contato := contato.tempo_ate_contato(tipo, a)
		var t_carga := contato.inicio_carga_salto(tipo, a)
		var t_salto := contato.atraso_salto(tipo, a)
		contato.iniciar_saque_humano(a, fis, tipo)
		var t := 0.0
		while t < t_contato - dt * 0.5:
			if t_salto >= 0.0:
				a.segurando_salto = t >= t_carga and t < t_salto
			a.passo(dt)
			fis.passo(dt)
			t += dt
		var y_ideal := Contato.altura_contato(tipo, a)
		verificar_perto(fis.posicao.y, y_ideal, 0.15, "%s: bola na altura do contato" % Contato.nome(tipo))
		if t_salto >= 0.0:
			verificar(not a.no_chao(), "viagem: atleta está no ar na hora do contato")
		contato.bater_saque_humano(a, fis, tipo, Vector3(0, 0, -5), Contato.zona_ideal(tipo).x + 0.1, res)
		verificar(res.qualidade > 0.6, "%s: contato no tempo certo tem qualidade boa (%.2f)" % [Contato.nome(tipo), res.qualidade])
		var q: Dictionary = fis.prever_queda()
		verificar(q["cruzou_rede"] and not q["tocou_rede"], "%s: bola passa a rede" % Contato.nome(tipo))
		a.free()


## Viagem sem pular: a bola ainda sai, mas o contato é ruim.
func test_viagem_sem_pular_tem_contato_ruim() -> void:
	var a := _sacador()
	var contato := Contato.new(cc, cb, cq, SEMENTE)
	var fis := FisicaBola.new(cb, cq)
	var res := Contato.Resultado.new()
	fis.lancar(Contato.ponto_contato_saque(TipoSaque.Tipo.VIAGEM, a), Vector3.ZERO)
	contato.bater_saque_humano(a, fis, TipoSaque.Tipo.VIAGEM, Vector3(0, 0, -5), 0.75, res)
	verificar(res.houve and res.velocidade.length() > 1.0, "bola sai da mão mesmo assim")
	verificar(res.qualidade < 0.3, "qualidade baixa sem pular (%.2f)" % res.qualidade)
	a.free()


func test_assinatura_antiga_dos_bots_continua() -> void:
	var a := _sacador()
	var contato := Contato.new(cc, cb, cq, SEMENTE)
	var fis := FisicaBola.new(cb, cq)
	contato.lancar_saque(a, fis, true)
	verificar(fis.velocidade.y > 0.0, "lançamento antigo sobe")
	verificar_igual(contato.tipo_saque_atual, -1, "tipo deduzido no contato")
	contato.lancar_saque(a, fis, false, TipoSaque.Tipo.POR_BAIXO)
	verificar_igual(contato.tipo_saque_atual, TipoSaque.Tipo.POR_BAIXO, "tipo guardado")
	verificar(Contato.nome(TipoSaque.Tipo.FLUTUANTE) == "Por cima (flutuante)", "nome em português")
	verificar(Contato.descricao(TipoSaque.Tipo.VIAGEM) != "", "descrição curta")
	a.free()
