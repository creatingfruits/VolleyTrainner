## Testes dos golpes de ataque (cortada, explorar o bloqueio, corte, meia) e da área de contato
## do corpo (bloqueio passivo nas mãos levantadas e bola no corpo).
extends CasoTeste

const DT := 1.0 / 120.0
var cb: ConfigBola = load("res://data/bola_oficial.tres")
var cq: ConfigQuadra = load("res://data/quadra_oficial.tres")
var cc: ConfigContato = load("res://data/contato_padrao.tres")


func _atleta(pos: Vector3, lado := 1, no_ar := false) -> Atleta:
	var a := Atleta.new()
	a.config = ConfigAtleta.new()
	a.config.tecnica = 1.0
	a.lado = lado
	a._ready()
	a.teleportar(pos)
	a.yaw = 0.0 if lado == 1 else 180.0  # de frente para a rede
	if no_ar:
		a.estado = Atleta.Estado.AR
	return a


## Atacante do lado 1 no ar perto da rede, com a bola parada na mão de ataque.
func _atacante(x := 2.5) -> Atleta:
	var a := _atleta(Vector3(x, 0.8, 1.2), 1, true)
	return a


func _bater(a: Atleta, fis: FisicaBola, contato: Contato, alvo: Vector3, op: OpcoesAtaque) -> Contato.Resultado:
	a.iniciar_acao(Atleta.Acao.ATAQUE)
	fis.lancar(a.ponto_contato(Atleta.Acao.ATAQUE), Vector3.ZERO)
	contato.opcoes_ataque = op
	var res := Contato.Resultado.new()
	contato.tentar(a, fis, alvo, res)
	fis.lancar(fis.posicao, res.velocidade, res.giro)
	return res


func test_cortada_perfeita_do_jogador_e_rapida() -> void:
	var a := _atacante()
	a.config = load("res://data/atleta_jogador.tres")
	var contato := Contato.new(cc, cb, cq, 5)
	var fis := FisicaBola.new(cb, cq)
	var res := _bater(a, fis, contato, Vector3(-2.0, 0, -6.0), OpcoesAtaque.com(1.0))
	verificar(res.velocidade.length() * 3.6 >= 85.0, "cortada perfeita passa de 85 km/h (%.0f)" % (res.velocidade.length() * 3.6))
	a.free()


func test_cortada_perfeita_cai_perto_da_mira() -> void:
	var contato := Contato.new(cc, cb, cq, 9)
	var fis := FisicaBola.new(cb, cq)
	var perto := 0
	for alvo in [Vector3(-3.4, 0, -7.0), Vector3(3.4, 0, -6.0), Vector3(-1.0, 0, -4.0), Vector3(2.0, 0, -7.5)]:
		var a := _atacante()
		_bater(a, fis, contato, alvo, OpcoesAtaque.com(1.0))
		var q: Dictionary = fis.prever_queda()
		if Vector2(q["ponto"].x - alvo.x, q["ponto"].z - alvo.z).length() < 0.8:
			perto += 1
		a.free()
	verificar(perto >= 3, "cortada perfeita cai a menos de 0,8 m da mira (%d/4)" % perto)


func test_corte_cai_curto_e_meia_cai_no_fundo_mais_devagar() -> void:
	var contato := Contato.new(cc, cb, cq, 11)
	var fis := FisicaBola.new(cb, cq)
	var a := _atacante()
	var forte := _bater(a, fis, contato, Vector3(-3.0, 0, -7.0), OpcoesAtaque.com(1.0)).velocidade.length()
	a.free()
	a = _atacante()
	_bater(a, fis, contato, Vector3(-3.5, 0, -7.0), OpcoesAtaque.com(1.0, false, OpcoesAtaque.Efeito.RETO, OpcoesAtaque.Golpe.CORTE))
	var q: Dictionary = fis.prever_queda()
	verificar(absf(q["ponto"].z) <= cc.dist_max_corte + 0.8, "corte cai curto, perto da rede (z=%.1f)" % q["ponto"].z)
	a.free()
	a = _atacante()
	var meia := _bater(a, fis, contato, Vector3(0.0, 0, -2.0), OpcoesAtaque.com(1.0, false, OpcoesAtaque.Efeito.RETO, OpcoesAtaque.Golpe.MEIA))
	q = fis.prever_queda()
	verificar(meia.velocidade.length() < forte * 0.75, "meia é mais lenta que a cortada")
	verificar(absf(q["ponto"].z) >= cc.dist_min_meia - 1.0, "meia passa o bloqueio e cai no fundo (z=%.1f)" % q["ponto"].z)
	a.free()


## Bloqueador do lado -1 no ar, colado na rede, de frente para o atacante.
func _bloqueador(x: float) -> Atleta:
	return _atleta(Vector3(x, 0.75, -0.35), -1, true)


func _voar_ate_contato_passivo(fis: FisicaBola, contato: Contato, b: Atleta, res: Contato.Resultado) -> bool:
	for _i in 120:
		fis.passo(DT)
		if contato.tentar_passivo(b, fis, res):
			return true
	return false


func test_explorar_passa_na_mao_de_fora_e_sai() -> void:
	var fora := 0
	var tocou := 0
	for s in 12:
		var contato := Contato.new(cc, cb, cq, 100 + s)
		var fis := FisicaBola.new(cb, cq)
		var a := _atacante(3.0)
		var b := _bloqueador(2.6)
		var centro := b.ponto_contato(Atleta.Acao.BLOQUEIO)
		var op := OpcoesAtaque.com(1.0, false, OpcoesAtaque.Efeito.RETO, OpcoesAtaque.Golpe.EXPLORAR)
		op.passagem = Vector3(centro.x + cc.meia_largura_maos * 0.85, centro.y - 0.05, centro.z)
		_bater(a, fis, contato, Vector3(5.0, 0, -2.0), op)
		var res := Contato.Resultado.new()
		if _voar_ate_contato_passivo(fis, contato, b, res):
			tocou += 1
			fis.lancar(fis.posicao, res.velocidade, res.giro)
			var q: Dictionary = fis.prever_queda()
			if not cq.ponto_dentro(q["ponto"], 0.0):
				fora += 1
		a.free()
		b.free()
	verificar(tocou >= 11, "a bola explorada pega na mão do bloqueio (%d/12)" % tocou)
	verificar(fora >= 7, "na maioria das vezes a bola espirra para fora (%d/12)" % fora)


func test_bloqueio_passivo_nas_maos_levantadas() -> void:
	var contato := Contato.new(cc, cb, cq, 3)
	var fis := FisicaBola.new(cb, cq)
	var a := _atacante(0.0)
	var b := _bloqueador(0.0)
	var mao := b.ponto_contato(Atleta.Acao.BLOQUEIO)
	var op := OpcoesAtaque.com(1.0, false, OpcoesAtaque.Efeito.RETO, OpcoesAtaque.Golpe.EXPLORAR)
	op.passagem = mao + Vector3(0, -0.1, 0)  # bem no meio das mãos
	_bater(a, fis, contato, Vector3(0, 0, -3.0), op)
	contato.golpe_ultimo_ataque = OpcoesAtaque.Golpe.CORTADA  # bola reta comum, sem explorar
	var res := Contato.Resultado.new()
	verificar(_voar_ate_contato_passivo(fis, contato, b, res), "bola nas mãos levantadas conta como bloqueio")
	verificar(res.e_bloqueio and res.passivo, "é bloqueio passivo")
	verificar(res.velocidade.z > 0.0, "a bola volta para o lado de quem atacou")
	a.free()
	b.free()


func test_bola_forte_no_corpo_desvia() -> void:
	var contato := Contato.new(cc, cb, cq, 3)
	var fis := FisicaBola.new(cb, cq)
	var d := _atleta(Vector3(0.0, 0.0, -5.0), -1)
	fis.lancar(Vector3(0.0, 1.3, -2.0), Vector3(0.0, 0.0, -20.0))
	var res := Contato.Resultado.new()
	var tocou := false
	for _i in 60:
		fis.passo(DT)
		if contato.tentar_passivo(d, fis, res):
			tocou = true
			break
	verificar(tocou, "bola forte no tronco conta como toque")
	verificar(res.velocidade.y > 0.0 and res.velocidade.length() < 20.0, "a bola sobe amortecida")
	# Bola fraca passando perto não conta (a pessoa desvia ou deixa passar).
	fis.lancar(Vector3(0.0, 1.3, -3.0), Vector3(0.0, 0.0, -5.0))
	tocou = false
	for _i in 60:
		fis.passo(DT)
		if contato.tentar_passivo(d, fis, res):
			tocou = true
	verificar(not tocou, "bola fraca não bate no corpo")
	d.free()
