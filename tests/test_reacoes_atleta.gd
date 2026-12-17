## Testes da API de reações/expressões do CorpoAtleta (sem árvore de cena).
extends CasoTeste

const DT := 1.0 / 60.0


func _novo_corpo() -> CorpoAtleta:
	var c := CorpoAtleta.new()
	c.configurar(ConfigAtleta.new(), AparenciaAtleta.new())
	return c


func _rodar(c: CorpoAtleta, p: Pose, n: int) -> void:
	for i in n:
		c.aplicar_pose(p, DT)


func test_comemorar_levanta_as_maos() -> void:
	var c := _novo_corpo()
	var p := Pose.new()
	_rodar(c, p, 60)
	var antes := c.ponto_mao(true).y
	c.comemorar(1.0)
	verificar_igual(c.reacao_atual(), CorpoAtleta.Reacao.COMEMORAR, "reação ativa")
	_rodar(c, p, 40)
	verificar(c.ponto_mao(true).y > antes + 0.5, "mãos sobem na comemoração")
	_rodar(c, p, 60)
	verificar_igual(c.reacao_atual(), CorpoAtleta.Reacao.NENHUMA, "reação expira sozinha")
	c.free()


func test_lamentar_nao_sobrepoe_acao() -> void:
	var c := _novo_corpo()
	var p := Pose.new()
	p.estado = Pose.Estado.MANCHETE
	c.lamentar(1.0)
	_rodar(c, p, 30)
	verificar(c._estado_efetivo(p) == Pose.Estado.MANCHETE, "ação em andamento tem prioridade")
	p.estado = Pose.Estado.PRONTO
	verificar(c._estado_efetivo(p) == Pose.Estado.LAMENTAR, "parado vira lamento")
	c.limpar_reacao()
	verificar(c._estado_efetivo(p) == Pose.Estado.PRONTO, "limpar_reacao volta ao normal")
	c.free()


func test_expressao_muda_com_estado_e_reacao() -> void:
	var c := _novo_corpo()
	var p := Pose.new()
	p.estado = Pose.Estado.PRONTO
	_rodar(c, p, 30)
	var boca_neutra: float = c._expr[CorpoAtleta.EX_ABERTA]
	p.estado = Pose.Estado.BATIDA
	p.progresso = 0.3
	_rodar(c, p, 30)
	verificar(c._expr[CorpoAtleta.EX_ABERTA] > boca_neutra + 0.5, "boca abre no ataque")
	c.reagir(CorpoAtleta.Reacao.BOM_PASSE)
	_rodar(c, p, 30)
	verificar(c._expr[CorpoAtleta.EX_FELIZ] > 0.9, "bom passe = olho feliz")
	c.reagir(CorpoAtleta.Reacao.ERRO)
	_rodar(c, p, 30)
	verificar(c._expr[CorpoAtleta.EX_CURVA] < -0.8, "erro = boca para baixo")
	c.free()


func test_piscada_e_olhar_chegam_ao_shader() -> void:
	var c := _novo_corpo()
	var p := Pose.new()
	var menor := 1.0
	for i in 600:
		c.aplicar_pose(p, DT)
		menor = minf(menor, float(c.material.get_shader_parameter("olho_abre")))
	verificar(menor < 0.3, "piscou em 10 s")
	c.free()
