## Testes das animações procedurais do CorpoAtleta (molas, squash & stretch, passinho, braçada,
## variantes de reação) e dos efeitos visuais novos (amassado da bola, poeira em disco).
extends CasoTeste

const DT := 1.0 / 60.0


## Fora da árvore o corpo usa a posição local como posição no mundo.
func _novo_corpo() -> CorpoAtleta:
	var c := CorpoAtleta.new()
	c.configurar(ConfigAtleta.new(), AparenciaAtleta.new())
	return c


func _rodar(c: CorpoAtleta, p: Pose, n: int) -> void:
	for i in n:
		c.aplicar_pose(p, DT)


func test_mola_assenta_no_alvo_e_passa_de_leve() -> void:
	var c := _novo_corpo()
	var x := 0.0
	var v := 0.0
	var maior := 0.0
	c._primeiro = false
	for i in 120:
		var m: Array = c._mola(x, v, 1.0, 20.0, CorpoAtleta.AMORT_MAOS, DT)
		x = m[0]
		v = m[1]
		maior = maxf(maior, x)
	verificar_perto(x, 1.0, 0.01, "mola chega no alvo")
	verificar(maior > 1.0 and maior < 1.15, "mola passa um pouco do alvo e volta (follow-through)")
	# Quadro muito lento (subpassos) continua estável.
	var m2: Array = c._mola(0.0, 0.0, 1.0, 40.0, CorpoAtleta.AMORT_MAOS, 0.25)
	verificar(absf(float(m2[0])) < 2.0, "mola estável com quadro lento")
	c.free()


func test_maos_chegam_na_manchete() -> void:
	var c := _novo_corpo()
	var p := Pose.new()
	_rodar(c, p, 30)
	p.estado = Pose.Estado.MANCHETE
	_rodar(c, p, 60)
	var e := c.ponto_mao(false)
	var d := c.ponto_mao(true)
	verificar(e.distance_to(d) < 0.2, "mãos juntas na plataforma da manchete")
	verificar(e.z < 0.0 and d.z < 0.0, "plataforma à frente do corpo")
	c.free()


func test_pouso_amassa_e_volta() -> void:
	var c := _novo_corpo()
	var p := Pose.new()
	c.position = Vector3(0, 0.8, 0)
	p.estado = Pose.Estado.SALTO_ATAQUE
	_rodar(c, p, 20)
	c.position = Vector3(0, 0.3, 0)
	_rodar(c, p, 3)
	c.position = Vector3.ZERO
	p.estado = Pose.Estado.PRONTO
	var menor := 1.0
	for i in 20:
		c.aplicar_pose(p, DT)
		menor = minf(menor, c.esqueleto.scale.y)
	verificar(menor < 0.95, "pouso amassa o boneco (obtido %.3f)" % menor)
	_rodar(c, p, 120)
	verificar_perto(c.esqueleto.scale.y, 1.0, 0.01, "volta ao normal depois do pouso")
	var vol := c.esqueleto.scale.x * c.esqueleto.scale.y * c.esqueleto.scale.z
	verificar_perto(vol, 1.0, 0.02, "squash conserva o volume")
	c.free()


func test_passinho_lateral_nao_cruza_os_pes() -> void:
	var c := _novo_corpo()
	var p := Pose.new()
	p.estado = Pose.Estado.DESLOCAMENTO
	p.velocidade = Vector3(2.5, 0, 0)
	var menor_sep := INF
	for i in 180:
		c.aplicar_pose(p, DT)
		menor_sep = minf(menor_sep, (c._pes[1] as Vector3).x - (c._pes[0] as Vector3).x)
	verificar(menor_sep > 0.12, "pés não se cruzam no passinho (menor separação %.3f)" % menor_sep)
	c.free()


func test_bracada_do_ataque_passa_pela_frente() -> void:
	var c := _novo_corpo()
	var p := Pose.new()
	p.estado = Pose.Estado.CARREGANDO_SALTO
	p.progresso = 1.0
	c._estado_ant = Pose.Estado.PASSADA
	_rodar(c, p, 30)
	verificar((c._maos[1] as Vector3).z > 0.1, "na carga do ataque as mãos vão para trás")
	p.estado = Pose.Estado.SALTO_ATAQUE
	var mais_a_frente := INF
	for i in 30:
		c.aplicar_pose(p, DT)
		mais_a_frente = minf(mais_a_frente, (c._maos[0] as Vector3).z)
	verificar(mais_a_frente < -0.1, "braçada leva a mão pela frente do corpo")
	verificar((c._maos[1] as Vector3).y > 1.5, "mão de ataque termina armada no alto")
	c.free()


func test_bloqueio_prepara_maos_nos_ombros() -> void:
	var c := _novo_corpo()
	c.position = Vector3(0, 0, 0.6)
	var p := Pose.new()
	_rodar(c, p, 20)
	p.estado = Pose.Estado.CARREGANDO_SALTO
	p.progresso = 0.5
	_rodar(c, p, 40)
	verificar(c._carga_de_bloqueio(), "carga parada perto da rede = bloqueio")
	verificar((c._maos[1] as Vector3).y > 1.1, "mãos na altura dos ombros antes do bloqueio")
	verificar((c._maos[1] as Vector3).z < 0.0, "mãos à frente antes do bloqueio")
	c.free()


func test_todas_as_comemoracoes_levantam_a_mao() -> void:
	for v in CorpoAtleta.Comemoracao.size():
		var c := _novo_corpo()
		var p := Pose.new()
		_rodar(c, p, 30)
		var antes := c.ponto_mao(true).y
		c.comemorar(5.0)
		c._variante = v
		_rodar(c, p, 50)
		verificar(c.ponto_mao(true).y > antes + 0.5, "comemoração %d levanta a mão" % v)
		c.free()


func test_lamento_maos_nos_joelhos() -> void:
	var c := _novo_corpo()
	var p := Pose.new()
	c.lamentar(5.0)
	c._variante = CorpoAtleta.Lamento.MAOS_NOS_JOELHOS
	_rodar(c, p, 60)
	verificar(c.ponto_mao(true).y < 0.8, "mãos descem até os joelhos")
	c._variante = CorpoAtleta.Lamento.MAOS_NA_CABECA
	_rodar(c, p, 60)
	verificar(c.ponto_mao(true).y > 1.5, "mãos na cabeça")
	c.free()


func test_bola_amassa_e_volta_redonda() -> void:
	var b := Bola.new()
	b.config_bola = load("res://data/bola_oficial.tres")
	b.config_quadra = load("res://data/quadra_oficial.tres")
	b._ready()
	b._amassar(Vector3(0, 15, 0))
	var base := b._base_amassada(0.01)
	verificar(base.y.length() < 0.95, "achata na direção do impacto")
	verificar(base.x.length() > 1.02, "alarga em volta")
	b._base_amassada(Bola.AMASSA_DURACAO)
	verificar(b._base_amassada(0.01) == Basis.IDENTITY, "volta a ser redonda")
	b._amassar(Vector3(0.5, 0, 0))
	verificar(b._base_amassada(0.01) == Basis.IDENTITY, "batida fraca não amassa")
	b.free()


func test_poeira_e_disco_e_feixes_existem() -> void:
	var cfg: ConfigEfeitos = load("res://data/config_efeitos.tres")
	var fx := EfeitosAmbiente.new()
	fx.configurar(load("res://data/quadra_oficial.tres"), cfg, null)
	var t := fx._textura_disco()
	verificar(t != null and t.fill == GradientTexture2D.FILL_RADIAL, "poeira desenhada como disco")
	fx.free()
	var cen := ConstrutorCenario.new()
	cen._ready()  # monta sem entrar na árvore (o executor roda antes da árvore existir)
	verificar(cen.get_node_or_null("FeixesPostes") != null, "feixes de luz dos postes criados")
	cen.free()


func test_leitura_bola_do_outro_lado() -> void:
	# Fundo de quadra: abaixa na defesa quando a bola está do outro lado.
	var c := _novo_corpo()
	c.position = Vector3(0, 0, 6.0)
	var p := Pose.new()
	p.olhar_para = Vector3(0, 2, 4.0)
	_rodar(c, p, 90)
	var pelve_neutra := c._pelve.y
	p.olhar_para = Vector3(0, 2, -4.0)
	_rodar(c, p, 120)
	verificar(c._leitura > 0.9, "percebe a bola do outro lado")
	verificar(c._pelve.y < pelve_neutra - 0.05, "abaixa na postura de defesa")
	c.free()
	# Junto da rede: mãos sobem para o bloqueio.
	var b := _novo_corpo()
	b.position = Vector3(0, 0, 0.8)
	_rodar(b, p, 120)
	verificar((b._maos[1] as Vector3).y > 1.2, "junto da rede ergue as mãos para bloquear")
	b.free()
