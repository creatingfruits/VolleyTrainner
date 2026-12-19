## Testes de CENA dos controles do jogador (rodados por tests/test_jogador_controles.gd num
## processo separado do Godot, porque o executor de testes roda antes da árvore existir).
## Monta a cena real do jogo e aperta os botões pelo mesmo caminho do dedo
## (Jogo._ao_apertar/_ao_soltar), avançando os quadros à mão (determinístico).
## Saída: uma linha "RESULTADO <teste> OK|FALHA" por teste e "FALHA_MSG <teste> <texto>".
## Uso direto: godot --headless --path . -s res://tools/playtest/controles_cena.gd [-- nome_do_teste]
extends SceneTree

var falhas: PackedStringArray = []


func _initialize() -> void:
	_rodar.call_deferred()


func _rodar() -> void:
	var filtro := OS.get_cmdline_user_args()
	for metodo in get_script().get_script_method_list():
		var nome: String = metodo["name"]
		if not nome.begins_with("test_") or (not filtro.is_empty() and not nome in filtro):
			continue
		falhas = []
		call(nome)
		print("RESULTADO %s %s" % [nome, "OK" if falhas.is_empty() else "FALHA"])
		for f in falhas:
			print("FALHA_MSG %s %s" % [nome, f])
	quit()


func verificar(condicao: bool, mensagem: String) -> void:
	if not condicao:
		falhas.append(mensagem)


func verificar_igual(obtido: Variant, esperado: Variant, mensagem: String) -> void:
	if obtido != esperado:
		falhas.append("%s (obtido %s, esperado %s)" % [mensagem, obtido, esperado])


func verificar_perto(obtido: float, esperado: float, tolerancia: float, mensagem: String) -> void:
	if absf(obtido - esperado) > tolerancia:
		falhas.append("%s (obtido %.4f, esperado %.4f ± %.4f)" % [mensagem, obtido, esperado, tolerancia])

const DT := 1.0 / 120.0

var cena: Node
var modo: Modo4x4
var jog: AtletaJogador
var contatos: Array = []  # [atleta, acao, qualidade]


func _montar(papel: int, bola_em_jogo := true) -> void:
	Sessao.autojogo = false
	Sessao.papel_jogador = papel
	cena = load("res://scenes/jogo.tscn").instantiate()
	root.add_child(cena)
	modo = cena.modo
	jog = cena.jogador
	modo.contato.rng.seed = 12345
	modo.contato_feito.connect(func(a, ac, q): contatos.append([a, ac, q]))
	if bola_em_jogo:
		modo.cerebros.clear()  # bots parados: só o jogador age
		modo._pausa = 0.0
		modo.contexto.fase = ContextoJogo.Fase.BOLA_EM_JOGO
		modo.arbitro.rally_ativo = false  # sem árbitro: nenhuma bola vira ponto


func _desmontar() -> void:
	cena.free()
	Engine.time_scale = 1.0


## Um quadro do jogo (1/120 s): tela (_process) e física do modo, como no aparelho.
func _passo(n := 1) -> void:
	for i in n:
		cena._ultimo_tick_us = Time.get_ticks_usec() - int(1e6 * DT)  # finge 1 quadro real
		cena._process(DT)
		jog._process(DT)
		modo._physics_process(DT)


func _apertar(id: StringName, segurar_passos := 0) -> void:
	cena._ao_apertar(id)
	if segurar_passos > 0:
		_passo(segurar_passos)
		cena._ao_soltar(id)


## Passa quadros até o jogador voltar ao chão (máx. 2 s).
func _ate_aterrissar() -> void:
	for i in 240:
		if jog.estado == Atleta.Estado.CHAO:
			return
		_passo()


func _por(p: Vector3, yaw := 0.0) -> void:
	jog.teleportar(p)
	jog.definir_direcao(yaw, -6.0)
	_passo()


## Contexto: a bola é do meu time (já houve 'toques' toques do meu lado, o último de um bot).
func _bola_nossa(toques: int) -> void:
	var c := modo.contexto
	c.ultimo_toque = c.atleta_com_papel(jog.lado, ContextoJogo.Papel.LIBERO if c.papel(jog) != ContextoJogo.Papel.LIBERO else ContextoJogo.Papel.PONTA_DIREITA)
	c.tipo_ultimo_toque = Atleta.Acao.TOQUE
	c.toques_lado = toques
	c.lado_posse = jog.lado


func _bola_deles(toques: int) -> void:
	var c := modo.contexto
	c.ultimo_toque = c.atleta_com_papel(-jog.lado, ContextoJogo.Papel.LEVANTADOR)
	c.tipo_ultimo_toque = Atleta.Acao.TOQUE
	c.toques_lado = toques
	c.lado_posse = -jog.lado


func _contatos_do_jogador(acao: Atleta.Acao) -> Array:
	return contatos.filter(func(x): return x[0] == jog and x[1] == acao)


# ------------------------------------------------------------------ Ataque

## Relato do dono: "ataca uma vez e o botão buga". Segurar/soltar ATAQUE tem que
## funcionar sempre, e nada pode ficar pendurado depois de aterrissar.
func test_ataque_responde_varias_vezes_seguidas() -> void:
	_montar(ContextoJogo.Papel.PONTA_ESQUERDA)
	_por(Vector3(-3.0, 0, 4.0))
	for vez in 4:
		cena._ao_apertar(&"ataque")
		_passo(30)
		verificar_igual(jog.estado, Atleta.Estado.CARREGANDO, "vez %d: segurar ATAQUE carrega o salto" % vez)
		cena._ao_soltar(&"ataque")
		_passo(2)
		verificar_igual(jog.estado, Atleta.Estado.AR, "vez %d: soltar ATAQUE salta" % vez)
		verificar_igual(modo.acao_armada_jogador, Atleta.Acao.ATAQUE, "vez %d: no ar a cortada fica armada" % vez)
		_ate_aterrissar()
		_passo(2)
		verificar_igual(modo.acao_armada_jogador, Atleta.Acao.NENHUMA, "vez %d: ao aterrissar a cortada desarma" % vez)
		verificar(not jog.segurando_salto, "vez %d: salto não fica 'segurado'" % vez)
		verificar(not cena._salto_de_ataque, "vez %d: salto de ataque limpo no chão" % vez)
		_passo(10)
	_desmontar()


## A cortada armada sai sozinha quando a bola passa pela mão; a câmera lenta liga no ar
## e desliga depois de aterrissar.
func test_cortada_armada_bate_sozinha_e_camera_lenta_volta() -> void:
	_montar(ContextoJogo.Papel.PONTA_ESQUERDA)
	_bola_nossa(2)
	_por(Vector3(-3.0, 0, 3.5))
	_apertar(&"ataque", 30)
	var lenta := false
	var pos_bola := false
	for i in 200:
		_passo()
		lenta = lenta or Engine.time_scale < 0.99
		if not pos_bola and jog.estado == Atleta.Estado.AR and jog.velocidade.y <= 0.5:
			# Bola caindo devagar bem na mão de quem bate.
			modo.bola.lancar(jog.ponto_contato(Atleta.Acao.ATAQUE) + Vector3(0, 0.25, 0), Vector3(0, -1.0, 0))
			pos_bola = true
		if jog.estado == Atleta.Estado.CHAO:
			break
	verificar(lenta, "câmera lenta liga com a cortada armada no ar")
	verificar_igual(_contatos_do_jogador(Atleta.Acao.ATAQUE).size(), 1, "a cortada armada bateu uma vez")
	_passo(60)
	verificar_perto(Engine.time_scale, 1.0, 0.001, "câmera lenta desliga depois de aterrissar")
	_desmontar()


## Relato do dono (v0.5.0): "ao pular pra atacar, não bate sozinho". Bola rápida passando
## um pouco ao lado da mão atravessava o alcance sem disparar a batida.
func test_cortada_armada_pega_bola_rapida_passando_ao_lado() -> void:
	_montar(ContextoJogo.Papel.PONTA_ESQUERDA)
	_bola_nossa(2)
	_por(Vector3(-3.0, 0, 3.5))
	_apertar(&"ataque", 30)
	var pos_bola := false
	for i in 200:
		_passo()
		if not pos_bola and jog.estado == Atleta.Estado.AR and jog.velocidade.y <= 0.5:
			# Bola atravessando de lado a 9 m/s, 0,55 m à frente da mão (fora do alcance antigo).
			var mao := jog.ponto_contato(Atleta.Acao.ATAQUE)
			modo.bola.lancar(mao + jog.frente() * 0.55 + Vector3(-1.2, 0, 0), Vector3(9.0, 0, 0))
			pos_bola = true
		if jog.estado == Atleta.Estado.CHAO:
			break
	verificar_igual(_contatos_do_jogador(Atleta.Acao.ATAQUE).size(), 1, "a cortada armada pegou a bola rápida")
	_desmontar()


## Relato do dono (v0.5.0): "não dá pra clicar no ataque de novo para atacar manualmente".
## 2º toque no ATAQUE no ar = batida na hora.
func test_segundo_toque_no_ar_bate_na_hora() -> void:
	_montar(ContextoJogo.Papel.PONTA_ESQUERDA)
	_bola_nossa(2)
	_por(Vector3(-3.0, 0, 3.5))
	_apertar(&"ataque", 30)
	for i in 60:
		_passo()
		if jog.estado == Atleta.Estado.AR and jog.velocidade.y <= 1.0:
			break
	verificar_igual(modo.acao_armada_jogador, Atleta.Acao.ATAQUE, "a cortada ficou armada no salto")
	cena._ao_apertar(&"ataque")
	verificar_igual(jog.acao, Atleta.Acao.ATAQUE, "2º toque no ar começa a batida na hora")
	verificar_igual(modo.acao_armada_jogador, Atleta.Acao.NENHUMA, "batida manual desarma a automática")
	cena._ao_soltar(&"ataque")
	modo.bola.lancar(jog.ponto_contato(Atleta.Acao.ATAQUE), Vector3(0, -0.5, 0))
	_passo(3)
	verificar_igual(_contatos_do_jogador(Atleta.Acao.ATAQUE).size(), 1, "a batida manual tocou a bola")
	_desmontar()


## BUG: ponta que chega cedo e salta parado perto da rede para atacar o levantamento do
## PRÓPRIO time recebe BLOQUEIO no lugar da cortada (jogo.gd _perto_rede_parado só olha
## distância e passada). O bloqueio deveria depender de quem tem a bola.
func test_ataque_parado_na_rede_com_bola_nossa_nao_vira_bloqueio() -> void:
	_montar(ContextoJogo.Papel.PONTA_ESQUERDA)
	_bola_nossa(2)
	_por(Vector3(-3.5, 0, 1.0))
	_apertar(&"ataque", 30)
	_passo(2)
	verificar(jog.acao != Atleta.Acao.BLOQUEIO, "salto de ataque com a bola do meu time não vira bloqueio")
	verificar_igual(modo.acao_armada_jogador, Atleta.Acao.ATAQUE, "a cortada fica armada")
	_desmontar()


## BUG: carregar o salto freia o atleta para 35% da velocidade, então quem segura ATAQUE
## correndo nunca tem "passada" (salto_com_passada exige > 35% da vel. máxima).
func test_segurar_ataque_correndo_mantem_a_passada() -> void:
	_montar(ContextoJogo.Papel.PONTA_ESQUERDA)
	_bola_nossa(2)
	_por(Vector3(-3.5, 0, 5.0))
	jog.entrada_mover = Vector2(0, -1)
	cena.controles.vetor_mover = Vector2(0, -1)
	for i in 60:  # corre 0,5 s
		cena.controles.vetor_mover = Vector2(0, -1)
		_passo()
	cena._ao_apertar(&"ataque")
	for i in 25:  # segura ~0,2 s correndo (passada curta de quem joga no celular)
		cena.controles.vetor_mover = Vector2(0, -1)
		_passo()
	cena._ao_soltar(&"ataque")
	_passo(2)
	verificar(jog.salto_com_passada, "segurar ATAQUE 0,2 s correndo ainda conta como salto com passada")
	_desmontar()


# ------------------------------------------------------------------ Bloqueio

## BUG (dono): o levantador andando de lado na rede para acompanhar o atacante saltava "com
## passada" e o pulo virava cortada (a bola ia para cima). Com a bola do adversário é bloqueio.
func test_bloqueio_andando_de_lado_na_rede() -> void:
	_montar(ContextoJogo.Papel.LEVANTADOR)
	_bola_deles(2)
	_por(Vector3(1.5, 0, 0.6), 0.0)
	modo.bola.fisica.posicao = Vector3(-1.0, 3.5, -2.0)  # bola levantada do lado deles
	for i in 40:  # anda de lado ~0,3 s (deslocamento de bloqueio)
		cena.controles.vetor_mover = Vector2(-1, 0)
		_passo()
	cena._ao_apertar(&"ataque")
	for i in 15:
		cena.controles.vetor_mover = Vector2(-1, 0)
		_passo()
	cena._ao_soltar(&"ataque")
	cena.controles.vetor_mover = Vector2.ZERO
	_passo(3)
	verificar(jog.salto_com_passada, "saltou em movimento (antes isso virava cortada)")
	verificar_igual(jog.acao, Atleta.Acao.BLOQUEIO, "pulo na rede com a bola do adversário é bloqueio")
	verificar(modo.acao_armada_jogador != Atleta.Acao.ATAQUE, "não arma cortada")
	_ate_aterrissar()
	_desmontar()


func test_bloqueio_perto_da_rede_contra_ataque_adversario() -> void:
	_montar(ContextoJogo.Papel.LEVANTADOR)
	_bola_deles(2)
	_por(Vector3(0.0, 0, 0.6))
	_passo(5)
	verificar_igual(cena.controles._botoes[&"acao"]["rotulo"], "BLOQUEAR", "botão de ação mostra BLOQUEAR parado na rede")
	_apertar(&"ataque", 20)
	_passo(2)
	verificar_igual(jog.acao, Atleta.Acao.BLOQUEIO, "saltar parado na rede bloqueia")
	verificar(modo.acao_armada_jogador != Atleta.Acao.ATAQUE, "bloqueio não liga a câmera lenta da cortada")
	# Bola atacada vindo do outro lado direto nas mãos do bloqueio.
	var mao := jog.ponto_contato(Atleta.Acao.BLOQUEIO)
	modo.bola.lancar(mao + Vector3(0, 0.1, -0.6), Vector3(0, -1.0, 8.0))
	for i in 30:
		_passo()
	verificar_igual(_contatos_do_jogador(Atleta.Acao.BLOQUEIO).size(), 1, "o bloqueio tocou a bola")
	_ate_aterrissar()
	verificar(jog.posicao_fisica().z > modo.regras.raio_corpo_rede_m, "bloqueio parado não encosta na rede")
	_desmontar()


# ------------------------------------------------------------------ Peixinho e botões fora de hora

## BUG: ATAQUE apertado durante o peixinho arma a cortada (câmera lenta com o jogador
## caído até levantar) ou, perto da rede, troca o PEIXINHO por BLOQUEIO no meio do mergulho.
func test_ataque_durante_peixinho_nao_arma_cortada() -> void:
	_montar(ContextoJogo.Papel.LIBERO)
	_por(Vector3(0, 0, 5.0))
	_apertar(&"peixinho")
	_passo(6)
	verificar_igual(jog.estado, Atleta.Estado.PEIXINHO, "mergulhou")
	_apertar(&"ataque", 3)
	verificar(modo.acao_armada_jogador != Atleta.Acao.ATAQUE, "ATAQUE no mergulho não arma cortada")
	verificar_igual(jog.acao, Atleta.Acao.PEIXINHO, "o mergulho continua sendo peixinho")
	_desmontar()


## BUG: segurando ATAQUE (carregando) + PEIXINHO: ao cair, _ao_aterrissar zera _salto_de_ataque
## e soltar ATAQUE não solta mais o salto -> segurando_salto preso; SALTAR/ATAQUE param de responder.
func test_soltar_ataque_depois_do_peixinho_nao_trava_o_salto() -> void:
	_montar(ContextoJogo.Papel.LIBERO)
	_por(Vector3(0, 0, 5.0))
	cena._ao_apertar(&"ataque")
	_passo(10)
	_apertar(&"peixinho")
	for i in 240:
		_passo()
		if jog.estado == Atleta.Estado.CHAO:
			break
	cena._ao_soltar(&"ataque")
	_passo(2)
	verificar(not jog.segurando_salto, "soltar ATAQUE solta o salto")
	_apertar(&"ataque")
	_passo(5)
	verificar_igual(jog.estado, Atleta.Estado.CARREGANDO, "ATAQUE volta a responder depois do peixinho")
	cena._ao_soltar(&"ataque")
	_desmontar()


## BUG: se o rally acaba com o jogador no ar/carregando o salto de ataque, o reposicionamento
## (teleporte) não emite 'aterrissou' e _salto_de_ataque fica true: o próximo SALTAR vira
## cortada armada (câmera lenta) sem ninguém apertar ATAQUE.
func test_reposicionar_entre_rallies_limpa_salto_de_ataque() -> void:
	_montar(ContextoJogo.Papel.PONTA_ESQUERDA)
	_por(Vector3(-3.0, 0, 4.0))
	cena._ao_apertar(&"ataque")
	_passo(10)
	modo._posicionar_todos()  # fim do rally: todos vão para a posição de saque/recepção
	cena._ao_soltar(&"ataque")
	_passo(5)
	_apertar(&"saltar", 20)
	_passo(2)
	verificar(modo.acao_armada_jogador != Atleta.Acao.ATAQUE, "SALTAR no rally seguinte não arma a cortada")
	_desmontar()


## Apertar tudo em qualquer momento (ponto, preparação, mergulho) não pode deixar o
## jogador travado: depois, ATAQUE e SALTAR funcionam e a câmera lenta está desligada.
func test_apertar_tudo_fora_de_hora_nao_trava() -> void:
	_montar(ContextoJogo.Papel.LEVANTADOR, false)
	modo.cerebros.clear()
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var ids := [&"ataque", &"saltar", &"manchete", &"toque", &"peixinho", &"chamar",
		&"lev_frente", &"lev_costas", &"lev_passar", &"lev_altura"]
	var fases := [ContextoJogo.Fase.PONTO, ContextoJogo.Fase.PREPARANDO_SAQUE, ContextoJogo.Fase.BOLA_EM_JOGO]
	var segurados := {}
	for i in 240:
		if i % 40 == 0:
			modo.contexto.fase = fases[(i / 40) % fases.size()]
		var id: StringName = ids[rng.randi() % ids.size()]
		if segurados.has(id):
			cena._ao_soltar(id)
			segurados.erase(id)
		else:
			cena._ao_apertar(id)
			segurados[id] = true
		_passo(rng.randi_range(1, 8))
	for id in segurados:
		cena._ao_soltar(id)
	modo.contexto.fase = ContextoJogo.Fase.BOLA_EM_JOGO
	modo.arbitro.rally_ativo = false
	for i in 300:  # levanta do chão, aterrissa etc.
		_passo()
	_por(Vector3(-2.0, 0, 4.0))
	verificar(not jog.segurando_salto, "nenhum salto 'segurado' sem dedo")
	_apertar(&"ataque")
	_passo(5)
	verificar_igual(jog.estado, Atleta.Estado.CARREGANDO, "ATAQUE responde depois da bagunça")
	cena._ao_soltar(&"ataque")
	_ate_aterrissar()
	_passo(60)
	verificar_igual(modo.acao_armada_jogador, Atleta.Acao.NENHUMA, "nada armado no chão")
	verificar_perto(Engine.time_scale, 1.0, 0.001, "sem câmera lenta no chão")
	_desmontar()


# ------------------------------------------------------------------ Manchete e toque armados

func test_manchete_armada_dispara_e_manda_para_o_levantador() -> void:
	_montar(ContextoJogo.Papel.LIBERO)
	_bola_deles(0)
	modo.contexto.ultimo_toque = null
	_por(Vector3(1.0, 0, 5.0), yaw_para(modo.zona_levantador(1) - Vector3(1.0, 0, 5.0)))
	var pc := jog.ponto_contato(Atleta.Acao.MANCHETE)
	modo.bola.lancar(pc + Vector3(0, 1.0, 0), Vector3.ZERO)
	_apertar(&"manchete", 2)  # ~0,45 s antes da bola chegar
	for i in 90:
		_passo()
	var m := _contatos_do_jogador(Atleta.Acao.MANCHETE)
	verificar_igual(m.size(), 1, "manchete armada saiu sozinha")
	if m.size() == 1:
		verificar(m[0][2] > 0.6, "contato bom com a bola no melhor ponto (q=%.2f)" % m[0][2])
		var z := modo.zona_levantador(1)
		var d := Vector2(modo.contexto.previsao_ponto.x - z.x, modo.contexto.previsao_ponto.z - z.z).length()
		verificar(d < 1.5, "recepção chega na zona do levantador (%.2f m)" % d)
	_desmontar()


## RECEBER com a bola vindo na altura da cabeça: a manchete não alcança (passaria por cima e
## cairia atrás); o jogador recebe de toque e manda para o levantador.
func test_bola_na_cabeca_recebe_de_toque() -> void:
	_montar(ContextoJogo.Papel.LIBERO)
	_bola_deles(2)
	var pos := Vector3(1.0, 0, 5.0)
	_por(pos, yaw_para(Vector3(0, 0, -1)))
	var cabeca := pos + Vector3(0, jog.config.altura * 1.05, 0.0)
	# Bola forte chegando na altura da cabeça (sobe e desce na mesma altura em 6 m).
	var t_voo := 4.0 / 14.0  # sai do nosso lado (perto da rede) para não bater na rede
	modo.bola.lancar(cabeca + Vector3(0, 0, -4.0), Vector3(0, 9.81 * t_voo * 0.5, 14.0))
	_apertar(&"manchete", 2)
	for i in 90:
		_passo()
	var t := _contatos_do_jogador(Atleta.Acao.TOQUE)
	verificar_igual(t.size(), 1, "recebeu de toque (manchetes: %d)" % _contatos_do_jogador(Atleta.Acao.MANCHETE).size())
	if t.size() == 1:
		verificar(modo.contexto.previsao_ponto.z > 0.0, "a bola fica do nosso lado")
		var z := modo.zona_levantador(1)
		var d := Vector2(modo.contexto.previsao_ponto.x - z.x, modo.contexto.previsao_ponto.z - z.z).length()
		verificar(d < 2.5, "toque de recepção vai para o levantador (%.2f m)" % d)
	_desmontar()


## Bola na cintura continua sendo manchete (o toque só entra quando a manchete não alcança).
func test_bola_baixa_continua_manchete() -> void:
	_montar(ContextoJogo.Papel.LIBERO)
	_bola_deles(2)
	var pos := Vector3(1.0, 0, 5.0)
	_por(pos, yaw_para(Vector3(0, 0, -1)))
	var pc := jog.ponto_contato(Atleta.Acao.MANCHETE)
	modo.bola.lancar(pc + Vector3(0, 1.0, 0), Vector3.ZERO)
	_apertar(&"manchete", 2)
	for i in 90:
		_passo()
	verificar_igual(_contatos_do_jogador(Atleta.Acao.MANCHETE).size(), 1, "bola caindo na manchete = manchete")
	verificar_igual(_contatos_do_jogador(Atleta.Acao.TOQUE).size(), 0, "sem toque")
	_desmontar()


## Peixinho salva a bola para CIMA e perto (dá tempo de um colega pegar), em vez de mandá-la longe.
func test_peixinho_joga_a_bola_para_cima() -> void:
	_montar(ContextoJogo.Papel.LIBERO)
	_bola_deles(2)
	var pos := Vector3(-2.0, 0, 6.0)
	_por(pos, yaw_para(Vector3(0, 0, -1)))
	_apertar(&"peixinho")
	_passo(4)
	var pc := jog.ponto_contato(Atleta.Acao.PEIXINHO)
	modo.bola.lancar(pc + Vector3(0, 0.15, -0.3), Vector3(0, -2.0, 5.0))
	var toque := Vector3.INF
	var apice := 0.0
	for i in 150:
		_passo()
		if toque == Vector3.INF and not _contatos_do_jogador(Atleta.Acao.PEIXINHO).is_empty():
			toque = modo.bola.fisica.posicao
		if toque != Vector3.INF:
			apice = maxf(apice, modo.bola.fisica.posicao.y)
	verificar(toque != Vector3.INF, "o peixinho tocou a bola")
	if toque != Vector3.INF:
		var q := modo.contexto.previsao_ponto
		var d := Vector2(q.x - toque.x, q.z - toque.z).length()
		verificar(d < 3.0, "a bola cai perto de onde foi salva (%.2f m)" % d)
		verificar(apice > 3.5, "a bola sobe bem (ápice %.2f m)" % apice)
		verificar(q.z > 0.0, "a bola salva fica do nosso lado")
	_desmontar()


## Hitbox do bloqueio: as mãos são uma "parede" — bola na altura dos antebraços ou na ponta
## dos dedos de lado também é tocada; longe dela, não.
func test_hitbox_do_bloqueio() -> void:
	_montar(ContextoJogo.Papel.LEVANTADOR)
	_por(Vector3(0.0, 0, 0.6))
	var c := jog.ponto_contato(Atleta.Acao.BLOQUEIO)
	var lat := jog.frente().cross(Vector3.UP)
	var ct := modo.contato
	verificar(ct.qualidade(jog, Atleta.Acao.BLOQUEIO, c) > 0.5, "no meio das mãos: bom")
	verificar(ct.qualidade(jog, Atleta.Acao.BLOQUEIO, c + Vector3(0, -0.45, 0)) > 0.3, "nos antebraços: toca")
	verificar(ct.qualidade(jog, Atleta.Acao.BLOQUEIO, c + lat * 0.45) >= 0.0, "na ponta dos dedos de lado: toca")
	verificar(ct.qualidade(jog, Atleta.Acao.BLOQUEIO, c + lat * 0.9) < 0.0, "longe de lado: não toca")
	verificar(ct.qualidade(jog, Atleta.Acao.BLOQUEIO, c + Vector3(0, 0.45, 0)) < 0.0, "muito acima: não toca")
	_desmontar()


## Apertar cedo demais não pode deixar nada armado para sempre (a janela expira).
func test_manchete_cedo_demais_expira() -> void:
	_montar(ContextoJogo.Papel.LIBERO)
	_por(Vector3(0, 0, 5.0))
	_apertar(&"manchete", 2)
	verificar_igual(modo.acao_armada_jogador, Atleta.Acao.MANCHETE, "armou")
	_passo(int(jog.controles.janela_armada_s / DT) + 5)
	verificar_igual(modo.acao_armada_jogador, Atleta.Acao.NENHUMA, "janela expirou sem bola")
	verificar_igual(jog.acao, Atleta.Acao.NENHUMA, "nenhuma ação aberta à toa")
	_desmontar()


## Relato do dono (v0.5.0): "não dá pra levantar nem dar toque, o botão fica bugado".
## Em 1ª pessoa o levantador para um pouco fora do lugar: bola chegando em arco 0,6 m ao
## lado da mão tem que sair no toque armado.
func test_toque_armado_pega_bola_um_pouco_fora_do_lugar() -> void:
	_montar(ContextoJogo.Papel.LEVANTADOR)
	_bola_nossa(1)
	var zona := modo.zona_levantador(1)
	_por(zona, yaw_para(Vector3(-1, 0, 0)))
	_passo(2)
	contatos.clear()
	var pc := jog.ponto_contato(Atleta.Acao.TOQUE) + Vector3(0.6, 0, 0)
	# Passe vindo do fundo: sai 4 m atrás e 1,5 m acima e cai na mão em ~0,9 s.
	var t := 0.9
	var ini := pc + Vector3(0, 1.5, 4.0)
	var v := (pc - ini) / t + Vector3(0, 0.5 * 9.81 * t, 0)
	modo.bola.lancar(ini, v)
	_apertar(&"toque", 2)
	for i in 150:
		_passo()
	verificar_igual(_contatos_do_jogador(Atleta.Acao.TOQUE).size(), 1, "toque armado saiu com a bola 0,6 m fora do lugar")
	_desmontar()


## 2º toque no TOQUE com a ação armada = toque na hora (manual), e o botão continua respondendo.
func test_segundo_toque_no_botao_toque_faz_na_hora() -> void:
	_montar(ContextoJogo.Papel.LEVANTADOR)
	_bola_nossa(1)
	_por(modo.zona_levantador(1))
	_passo(2)
	cena._ao_apertar(&"toque")
	cena._ao_soltar(&"toque")
	verificar_igual(modo.acao_armada_jogador, Atleta.Acao.TOQUE, "1º toque arma")
	cena._ao_apertar(&"toque")
	cena._ao_soltar(&"toque")
	verificar_igual(jog.acao, Atleta.Acao.TOQUE, "2º toque faz o toque na hora")
	_passo(60)
	verificar_igual(jog.acao, Atleta.Acao.NENHUMA, "toque sem bola acaba sozinho")
	cena._ao_apertar(&"toque")
	cena._ao_soltar(&"toque")
	verificar_igual(modo.acao_armada_jogador, Atleta.Acao.TOQUE, "botão volta a responder depois")
	_desmontar()


## Pedido do dono (v0.6): poucos botões. Um botão de ação que muda com a jogada.
func test_botao_de_acao_muda_com_a_jogada() -> void:
	_montar(ContextoJogo.Papel.LIBERO)
	_por(Vector3(0.5, 0, 5.0))
	var rot := func() -> String: return cena.controles._botoes[&"acao"]["rotulo"]
	_passo(3)
	verificar_igual(rot.call(), "PULAR", "sem bola em jogo no meu lado: pular")
	# Saque do adversário vindo na minha direção: receber (manchete).
	_bola_deles(0)
	modo.contexto.ultimo_toque = null
	modo.contexto.toques_lado = 0
	modo.contexto.lado_posse = jog.lado
	modo.contexto.previsao_ponto = Vector3(0.8, 0, 5.5)
	_passo(3)
	verificar_igual(rot.call(), "RECEBER", "bola vindo para mim: receber")
	verificar_igual(cena._id_acao(), &"manchete", "o botão de ação faz manchete")
	# 3º toque do meu time: perto da rede ataca; lá no fundo só dá para devolver de manchete.
	_bola_nossa(2)
	_por(Vector3(0.5, 0, 5.6))
	modo.contexto.previsao_ponto = Vector3(0.8, 0, 5.9)
	_passo(3)
	verificar_igual(rot.call(), "RECEBER", "3º toque no fundo da quadra: manchete")
	_por(Vector3(0.5, 0, 3.5))
	modo.contexto.previsao_ponto = Vector3(0.8, 0, 3.8)
	_passo(3)
	verificar_igual(rot.call(), "ATACAR", "3º toque perto da rede: atacar")
	_desmontar()


func test_botao_de_acao_levantador_levanta() -> void:
	_montar(ContextoJogo.Papel.LEVANTADOR)
	var zona := modo.zona_levantador(1)
	_por(zona)
	_bola_nossa(1)
	modo.contexto.previsao_ponto = zona + Vector3(0.3, 0, 0.3)
	_passo(3)
	verificar_igual(cena.controles._botoes[&"acao"]["rotulo"], "LEVANTAR", "levantador com o 1º toque feito: levantar")
	cena._ao_botao(&"acao")
	cena._ao_botao_solto(&"acao")
	verificar_igual(modo.acao_armada_jogador, Atleta.Acao.TOQUE, "botão de ação arma o toque")
	verificar_igual(modo.contexto.chamada, jog, "quem aperta assume a bola (minha!)")
	_desmontar()


## O ímã de posição leva a mão até a bola quando o jogador parou um pouco longe.
func test_ima_de_posicao_leva_a_mao_ate_a_bola() -> void:
	_montar(ContextoJogo.Papel.LIBERO)
	_bola_deles(0)
	modo.contexto.ultimo_toque = null
	_por(Vector3(1.0, 0, 5.0))
	var pc := jog.ponto_contato(Atleta.Acao.MANCHETE)
	# Bola caindo 1,5 m ao lado da mão (fora do alcance da manchete) — só o ímã resolve.
	var queda := pc + Vector3(1.5, 0.0, 0.0)
	modo.bola.lancar(queda + Vector3(0, 1.0, 0), Vector3.ZERO)
	cena._ao_apertar(&"manchete")
	cena._ao_soltar(&"manchete")
	for i in 150:
		_passo()
	verificar_igual(_contatos_do_jogador(Atleta.Acao.MANCHETE).size(), 1, "o ímã levou a mão até a bola")
	_desmontar()


static func yaw_para(d: Vector3) -> float:
	return rad_to_deg(atan2(-d.x, -d.z))


## Levantador na zona com a bola caindo na mão do toque; escolhe pelos botões.
func _levantar(opcao_id: StringName, altura: int) -> Dictionary:
	_bola_nossa(1)
	contatos.clear()
	var zona := modo.zona_levantador(1)
	_por(zona, yaw_para(Vector3(-1, 0, 0)))
	_passo(2)
	modo.escolha_levantamento = -1
	modo.altura_automatica = false  # este teste escolhe a altura pelos botões (modo avançado)
	if opcao_id != &"":
		_apertar(opcao_id, 1)
	while modo.altura_levantamento != altura:
		_apertar(&"lev_altura", 1)
	var pc := jog.ponto_contato(Atleta.Acao.TOQUE)
	modo.bola.lancar(pc + Vector3(0, 0.8, 0), Vector3.ZERO)
	_apertar(&"toque", 2)
	var apice := 0.0
	var depois := false
	for i in 150:
		_passo()
		if not _contatos_do_jogador(Atleta.Acao.TOQUE).is_empty():
			depois = true
		if depois:
			apice = maxf(apice, modo.bola.fisica.posicao.y)
	var t := _contatos_do_jogador(Atleta.Acao.TOQUE)
	return {"tocou": t.size() == 1, "q": t[0][2] if t.size() == 1 else -1.0,
		"queda": modo.contexto.previsao_ponto, "apice": apice}


func test_levantamento_vai_para_a_opcao_e_altura_escolhidas() -> void:
	_montar(ContextoJogo.Papel.LEVANTADOR)
	# De frente para a rede (padrão), FRENTE = ponta esquerda e COSTAS = ponta direita.
	var botoes := {&"lev_frente": Modo4x4.LEV_ESQUERDA, &"lev_costas": Modo4x4.LEV_DIREITA}
	var apices: Array[float] = jog.controles.apices_levantamento
	for id in botoes:
		for altura in 3:
			var r := _levantar(id, altura)
			var nome := "%s/%d" % [id, altura]
			verificar(r["tocou"], nome + ": o toque armado saiu")
			if not r["tocou"]:
				continue
			var alvo: Vector3 = modo.opcoes_levantamento()[botoes[id]]
			var q: Vector3 = r["queda"]
			var erro := Vector2(q.x - alvo.x, q.z - alvo.z).length()
			verificar(erro < 1.0, "%s: bola cai perto da opção (erro %.2f m, q=%.2f)" % [nome, erro, r["q"]])
			verificar_perto(r["apice"], apices[altura], 0.2, nome + ": altura do levantamento")
	_desmontar()


## Levantamento livre (sem botões): olhando para o chão da quadra, a bola cai no ponto olhado;
## a altura sai da distância (longe = mais alta).
func test_levantamento_livre_vai_para_onde_olha() -> void:
	_montar(ContextoJogo.Papel.LEVANTADOR)
	verificar(modo.altura_automatica and modo.golpe_automatico, "padrão: altura e golpe automáticos")
	var zona := modo.zona_levantador(1)
	var alvos := [Vector3(-3.0, 0, 1.0), Vector3(2.5, 0, 3.5), Vector3(-1.0, 0, 5.0)]
	var apices: Array[float] = []
	for alvo in alvos:
		_bola_nossa(1)
		contatos.clear()
		_por(zona)
		var olhos: Vector3 = zona + Vector3(0, jog.config.altura_olhos(), 0)
		var d: Vector3 = alvo - olhos
		var pitch := rad_to_deg(atan2(d.y, Vector2(d.x, d.z).length()))
		jog.definir_direcao(yaw_para(Vector3(d.x, 0, d.z)), pitch)
		_passo(3)
		var livre := modo.alvo_levantamento_livre()
		verificar(Vector2(livre.x - alvo.x, livre.z - alvo.z).length() < 0.5,
			"alvo livre segue o olhar (%s → %s)" % [alvo, livre])
		var pc := jog.ponto_contato(Atleta.Acao.TOQUE)
		modo.bola.lancar(pc + Vector3(0, 0.8, 0), Vector3.ZERO)
		_apertar(&"toque", 2)
		var apice := 0.0
		for i in 150:
			_passo()
			if not _contatos_do_jogador(Atleta.Acao.TOQUE).is_empty():
				apice = maxf(apice, modo.bola.fisica.posicao.y)
		verificar_igual(_contatos_do_jogador(Atleta.Acao.TOQUE).size(), 1, "o toque saiu")
		var q := modo.contexto.previsao_ponto
		verificar(Vector2(q.x - alvo.x, q.z - alvo.z).length() < 1.2,
			"bola cai perto do ponto olhado (%s, caiu %s)" % [alvo, q])
		apices.append(apice)
	verificar(apices[2] > apices[0] - 0.05 or apices[1] > apices[0] - 0.05, "longe sobe mais que perto (%s)" % [apices])
	_desmontar()


## Olhando para cima (seguindo a bola), virar para o lado escolhe um ponto na faixa da rede:
## mais de lado = mais longe.
func test_levantamento_livre_pelo_lado_do_olhar() -> void:
	_montar(ContextoJogo.Papel.LEVANTADOR)
	_por(Vector3(1.0, 0, 1.2))
	jog.definir_direcao(60.0, 40.0)  # virado para a esquerda, olhando para cima
	_passo(3)
	var a := modo.alvo_levantamento_livre()
	jog.definir_direcao(85.0, 40.0)
	_passo(3)
	var b := modo.alvo_levantamento_livre()
	verificar(a.x < 1.0 and b.x < a.x, "mais de lado = mais longe para a esquerda (%.2f, %.2f)" % [a.x, b.x])
	verificar_perto(a.z, Modo4x4.LEV_DIST_REDE, 0.01, "na faixa de ataque junto da rede")
	_desmontar()


## Golpe automático pela mira: curta = finta; ângulo fechado curto = corte; fundo = cortada.
func test_golpe_automatico_pela_mira() -> void:
	_montar(ContextoJogo.Papel.PONTA_ESQUERDA)
	_por(Vector3(-3.0, 0, 0.8))
	var fin := modo.golpe_pela_mira(Vector3(-2.5, 0, -1.0))
	verificar(fin.finta, "mira curta logo depois da rede = finta")
	var cor := modo.golpe_pela_mira(Vector3(2.8, 0, -1.8))
	verificar_igual(cor.golpe, OpcoesAtaque.Golpe.CORTE, "ângulo fechado e curto = corte")
	var cort := modo.golpe_pela_mira(Vector3(1.0, 0, -6.5))
	verificar(not cort.finta and cort.golpe == OpcoesAtaque.Golpe.CORTADA, "fundo = cortada forte")
	verificar_perto(cort.forca, 1.0, 0.001, "força máxima")
	_desmontar()


func test_segunda_bola_passa_para_o_outro_lado() -> void:
	_montar(ContextoJogo.Papel.LEVANTADOR)
	_bola_nossa(1)
	var zona := modo.zona_levantador(1)
	_por(zona)
	jog.definir_direcao(0.0, -25.0)  # olhando para a quadra adversária
	_passo(3)
	var r := _levantar(&"lev_passar", 1)
	verificar(r["tocou"], "o toque saiu")
	verificar(r["queda"].z < 0.0, "2ª bola cai do outro lado (z=%.2f)" % r["queda"].z)
	_desmontar()


## BUG: a escolha do levantamento (inclusive "2ª BOLA") só é zerada quando o JOGADOR toca;
## se um bot levantar no lugar dele, ela vale até o próximo toque do jogador, em outro rally
## (um toque de recepção pode ir para o outro lado).
func test_escolha_do_levantamento_nao_sobra_para_o_rally_seguinte() -> void:
	_montar(ContextoJogo.Papel.LEVANTADOR)
	_bola_nossa(1)
	_passo(2)
	_apertar(&"lev_passar", 1)
	verificar_igual(modo.escolha_levantamento, Modo4x4.LEV_PASSAR, "escolheu 2ª bola")
	modo._preparar_saque()  # rally acabou sem o jogador tocar
	verificar_igual(modo.escolha_levantamento, -1, "escolha zerada no rally seguinte")
	_desmontar()


## BUG: o levantador que fez a recepção ainda vê os botões de levantamento e o TOQUE
## pulsando: levantar a própria bola = dois toques.
func test_nao_sugere_levantar_a_propria_recepcao() -> void:
	_montar(ContextoJogo.Papel.LEVANTADOR)
	var c := modo.contexto
	c.ultimo_toque = jog
	c.tipo_ultimo_toque = Atleta.Acao.MANCHETE
	c.toques_lado = 1
	c.lado_posse = jog.lado
	_passo(2)
	verificar(not cena._hora_de_levantar(), "sem botões de levantamento depois do próprio 1º toque")
	_desmontar()


# ------------------------------------------------------------------ Saque (só confere que ainda funciona)

func test_saque_do_jogador_passa_a_rede() -> void:
	# O 1º saque é do papel ordem_saque[0] do time que começa sacando.
	var f: Formacao4x4 = load("res://data/formacao_4x4.tres")
	_montar(f.papel_sacador(0), false)
	if modo.contexto.sacador != jog:
		verificar(true, "")
		_desmontar()
		return
	modo.cerebros.clear()
	for i in 240:
		_passo()
		if modo.contexto.fase == ContextoJogo.Fase.SAQUE:
			break
	verificar_igual(modo.contexto.fase, ContextoJogo.Fase.SAQUE, "chegou a hora do saque")
	# Mira no fundo da quadra adversária (olhando um pouco para baixo, como no celular).
	var o := jog.olhos.global_position
	var alvo := Vector3(0, 0, -6.0)
	jog.definir_direcao(0.0, rad_to_deg(atan2(-o.y, o.z - alvo.z)))
	_passo(2)
	modo.jogador_sacar()
	modo.jogador_sacar()
	var passou := false
	for i in 400:
		_passo()
		if modo.bola.fisica.posicao.z < 0.0:
			passou = true
			break
	verificar_igual(_contatos_do_jogador(Atleta.Acao.SAQUE_BATER).size(), 1, "o saque bateu")
	verificar(passou, "o saque passou a rede (tipo %d, bola em %s, mira %s)" % [modo.tipo_saque_jogador,
		modo.bola.fisica.posicao, jog.ponto_mirado(modo.quadra)])
	_desmontar()


## Pausa: congela a partida, solta os botões segurados, volta com CONTINUAR; configurações
## mudadas na pausa valem na hora (sensibilidade, tamanho dos botões, câmera lenta).
func test_pausa_e_configuracoes() -> void:
	_montar(ContextoJogo.Papel.PONTA_ESQUERDA)
	cena._ao_botao(&"acao")
	verificar(cena._id_acao_ativa != &"", "botão de ação segurado antes da pausa")
	cena.pausar()
	verificar(cena.pausado(), "pausou")
	verificar(paused, "a árvore ficou pausada")
	verificar_igual(Engine.time_scale, 1.0, "pausar zera a câmera lenta")
	cena.controles._dedos_botao[0] = &"acao"
	cena.controles.soltar_tudo()
	verificar_igual(cena._id_acao_ativa, &"", "pausar solta o botão de ação")
	cena._abrir_configuracoes()
	var tela: TelaConfiguracoes = cena._tela_config
	verificar(tela != null and tela.process_mode == Node.PROCESS_MODE_ALWAYS, "configurações abrem na pausa")
	var base: float = cena._sensibilidade_base
	Sessao.definir("sensibilidade", 2.0)
	Sessao.definir("tamanho_botoes", 1.2)
	tela.mudou.emit("sensibilidade")
	verificar_perto(cena.controles_cfg.sensibilidade, base * 2.0, 0.0001, "sensibilidade vale na hora")
	verificar_perto(cena.controles.controles.tamanho_botoes, 1.2, 0.0001, "botões maiores na hora")
	cena.voltar()
	verificar(not is_instance_valid(cena._tela_config) or cena._tela_config == null, "voltar fecha as configurações")
	verificar(cena.pausado(), "...e continua na pausa")
	cena.voltar()
	verificar(not cena.pausado() and not paused, "voltar de novo retoma o jogo")
	# Câmera lenta desligada: a cortada armada não deixa o tempo lento.
	Sessao.definir("camera_lenta", false)
	modo.acao_armada_jogador = Atleta.Acao.ATAQUE
	_passo(30)
	verificar_igual(Engine.time_scale, 1.0, "sem câmera lenta nas configurações")
	modo.acao_armada_jogador = Atleta.Acao.NENHUMA
	Sessao.restaurar_padrao()
	_desmontar()


## Vozes: numa partida só de bots, os jogadores gritam várias frases diferentes (chamada,
## reações ao ponto...), sempre com áudio e respeitando o intervalo entre falas.
func test_vozes_numa_partida() -> void:
	Sessao.autojogo = true
	cena = load("res://scenes/jogo.tscn").instantiate()
	root.add_child(cena)
	modo = cena.modo
	jog = cena.jogador
	var v: VozesJogadas = modo.vozes
	verificar(v != null, "o jogo tem vozes")
	verificar_igual(v.quantidade_frases(), VozesJogadas.FRASES.size() * 3, "18 frases × 3 vozes carregadas")
	var baloes := [0]
	v.falou.connect(func(_a, _t): baloes[0] += 1)
	for i in 120 * 90:  # 90 s de jogo
		cena._ultimo_tick_us = Time.get_ticks_usec() - int(1e6 * DT)
		cena._process(DT)
		jog._process(DT)
		modo._physics_process(DT)
	var frases := {}
	for item in v.historico:
		frases[item[1]] = true
	verificar(frases.has(&"minha"), "alguém chamou MINHA! (%s)" % [frases.keys()])
	verificar(frases.size() >= 4, "pelo menos 4 frases diferentes (%s)" % [frases.keys()])
	verificar_igual(baloes[0], v.historico.size(), "cada fala mostra um balão")
	Sessao.autojogo = false
	_desmontar()
