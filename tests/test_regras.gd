## Testes do árbitro (Arbitro + ConfigRegras), com trajetórias reais da FisicaBola e chamadas sintéticas.
extends CasoTeste

const CFG_BOLA := preload("res://data/bola_oficial.tres")
const CFG_QUADRA := preload("res://data/quadra_oficial.tres")
const REGRAS_4X4 := preload("res://data/regras_4x4.tres")
const DT := 1.0 / 120.0
const A := Arbitro.LADO_A
const B := Arbitro.LADO_B
const T := Arbitro.Tipo
const M := Arbitro.Motivo

var _pontos: Array = []


func _arbitro(cfg: ConfigRegras = REGRAS_4X4) -> Arbitro:
	_pontos.clear()
	var arb := Arbitro.new(cfg, CFG_QUADRA)
	arb.ponto.connect(func(lado: int, motivo: int, desc: String) -> void:
		_pontos.append({"lado": lado, "motivo": motivo, "desc": desc}))
	return arb


func _bola() -> FisicaBola:
	var b := FisicaBola.new(CFG_BOLA, CFG_QUADRA)
	b.flutuacao_ativa = false
	return b


## Saca de verdade: registra o toque do saque e simula até ter ponto (ou max_t).
func _sacar(arb: Arbitro, pos: Vector3, vel: Vector3, sacador := A, max_t := 6.0) -> void:
	var b := _bola()
	arb.iniciar_rally(sacador)
	arb.registrar_toque(1, sacador, T.SAQUE, 0.0)
	b.lancar(pos, vel)
	var t := 0.0
	while t < max_t and arb.rally_ativo:
		b.passo(DT)
		t += DT
		arb.processar_bola(b, t)


func _verificar_ponto(lado: int, motivo: int, msg: String) -> void:
	verificar_igual(_pontos.size(), 1, msg + ": exatamente 1 ponto")
	if _pontos.size() >= 1:
		verificar_igual(_pontos[0]["lado"], lado, msg + ": lado vencedor")
		verificar_igual(_pontos[0]["motivo"], motivo, msg + ": motivo")


# ---- eventos sintéticos

func _chao(arb: Arbitro, p: Vector3) -> void:
	var b := _bola()
	b.posicao = Vector3(p.x, 0.1, p.z)
	b.eventos = FisicaBola.Evento.TOCOU_CHAO
	b.ponto_chao = p
	arb.processar_bola(b)


func _cruzar(arb: Arbitro, sentido: int, dentro := true, x := 0.0, y := 3.0) -> void:
	var b := _bola()
	b.posicao = Vector3(x, y, 0.1 * sentido)
	b.eventos = FisicaBola.Evento.CRUZOU_REDE
	b.sentido_cruzamento = sentido
	b.cruzou_dentro = dentro
	b.ponto_cruzamento = Vector3(x, y, 0.0)
	arb.processar_bola(b)


## Saque de A já do outro lado (rally em andamento com posse de B).
func _rally_com_posse_b(arb: Arbitro) -> void:
	arb.iniciar_rally(A)
	arb.registrar_toque(1, A, T.SAQUE, 0.0)
	_cruzar(arb, -1)


# ---------------------------------------------------------------- Saque (física real)

func test_saque_que_nao_passa_a_rede_e_ponto_do_receptor() -> void:
	var arb := _arbitro()
	_sacar(arb, Vector3(0, 2.5, 8.5), Vector3(0, 3, -5))
	_verificar_ponto(B, M.NAO_PASSOU_REDE, "saque curto")
	if _pontos.size() > 0:
		verificar(_pontos[0]["desc"].begins_with("Bola não passou a rede"), "texto em PT-BR")


func test_saque_na_rede_caindo_no_proprio_lado() -> void:
	var arb := _arbitro()
	_sacar(arb, Vector3(0, 2.2, 4), Vector3(0, 1, -10))
	_verificar_ponto(B, M.NAO_PASSOU_REDE, "saque na rede")


func test_saque_por_fora_da_antena() -> void:
	var arb := _arbitro()
	_sacar(arb, Vector3(6, 3, 8.5), Vector3(0, 4, -14))
	_verificar_ponto(B, M.FORA_DAS_ANTENAS, "saque por fora da antena")


func test_bola_na_antena() -> void:
	var arb := _arbitro()
	_sacar(arb, Vector3(4.5, 3, 6), Vector3(0, 3, -10))
	_verificar_ponto(B, M.ANTENA, "bola na antena")


func test_saque_dentro_e_ponto_do_sacador() -> void:
	var arb := _arbitro()
	var origem := Vector3(0, 3, 9.5)
	var vel := FisicaBola.resolver_lancamento(CFG_BOLA, CFG_QUADRA, origem,
		Vector3(1, CFG_BOLA.raio(), -6), 18.0)
	_sacar(arb, origem, vel)
	_verificar_ponto(A, M.BOLA_NO_CHAO_DENTRO, "saque dentro")


func test_saque_longo_fora() -> void:
	var arb := _arbitro()
	var origem := Vector3(0, 3, 9.5)
	var vel := FisicaBola.resolver_lancamento(CFG_BOLA, CFG_QUADRA, origem,
		Vector3(0, CFG_BOLA.raio(), -11), 20.0)
	_sacar(arb, origem, vel)
	_verificar_ponto(B, M.BOLA_FORA, "saque longo")


func test_saque_do_lado_b_dentro() -> void:
	var arb := _arbitro()
	var origem := Vector3(0, 3, -9.5)
	# Saque "viagem" alto (o tenso de 17 m/s pega na fita: a física e o árbitro tratam isso).
	var vel := FisicaBola.resolver_por_altura(CFG_BOLA, CFG_QUADRA, origem,
		Vector3(0, CFG_BOLA.raio(), 5), 4.5)
	_sacar(arb, origem, vel, B)
	_verificar_ponto(B, M.BOLA_NO_CHAO_DENTRO, "saque de B dentro")


func test_saque_na_rede_que_passa_vale_ou_nao() -> void:
	# Bola raspando na fita e caindo do outro lado.
	var origem := Vector3(0, 2.6, 3)
	var vel := Vector3(0, 1.6, -9)
	var arb := _arbitro()
	_sacar(arb, origem, vel)
	verificar_igual(_pontos.size(), 1, "saque na fita: houve ponto")
	if _pontos.size() == 1 and _pontos[0]["motivo"] != M.NAO_PASSOU_REDE:
		verificar_igual(_pontos[0]["lado"], A, "regra moderna: saque na rede que passa vale")
		var cfg: ConfigRegras = REGRAS_4X4.duplicate()
		cfg.saque_na_rede_vale = false
		arb = _arbitro(cfg)
		_sacar(arb, origem, vel)
		_verificar_ponto(B, M.SAQUE_NA_REDE, "regra antiga: saque na rede é falta")
	else:
		verificar(false, "trajetória de teste deveria passar raspando a fita")


func test_tempo_de_saque() -> void:
	var arb := _arbitro()
	arb.iniciar_rally(A, 10.0)
	arb.atualizar(17.9)
	verificar(arb.rally_ativo, "dentro dos 8 s")
	arb.atualizar(18.1)
	_verificar_ponto(B, M.TEMPO_DE_SAQUE, "passou dos 8 s")


func test_tempo_de_saque_desligado() -> void:
	var cfg: ConfigRegras = REGRAS_4X4.duplicate()
	cfg.saque_tempo_limite_s = 0.0
	var arb := _arbitro(cfg)
	arb.iniciar_rally(A)
	arb.atualizar(100.0)
	verificar(arb.rally_ativo, "limite 0 desliga")


func test_time_que_sacou_toca_antes_de_passar() -> void:
	var arb := _arbitro()
	arb.iniciar_rally(A)
	arb.registrar_toque(1, A, T.SAQUE, 0.0)
	arb.registrar_toque(2, A, T.TOQUE, 0.4)
	_verificar_ponto(B, M.SAQUE_ERRADO, "companheiro tocou no saque")


func test_bloqueio_de_saque_e_falta() -> void:
	var arb := _arbitro()
	arb.iniciar_rally(A)
	arb.registrar_toque(1, A, T.SAQUE, 0.0)
	arb.registrar_toque(5, B, T.BLOQUEIO, 0.5)
	_verificar_ponto(A, M.BLOQUEIO_DE_SAQUE, "bloqueio de saque")


# ---------------------------------------------------------------- Chão dentro/fora (sintético)

func test_bola_dentro_e_fora_em_cada_lado() -> void:
	var arb := _arbitro()
	_rally_com_posse_b(arb)
	_chao(arb, Vector3(2, 0, -5))
	_verificar_ponto(A, M.BOLA_NO_CHAO_DENTRO, "dentro no lado B")

	arb = _arbitro()
	_rally_com_posse_b(arb)
	arb.registrar_toque(5, B, T.MANCHETE, 0.5)
	_cruzar(arb, 1)
	_chao(arb, Vector3(-3, 0, 6))
	_verificar_ponto(B, M.BOLA_NO_CHAO_DENTRO, "dentro no lado A")

	arb = _arbitro()
	_rally_com_posse_b(arb)
	arb.registrar_toque(5, B, T.MANCHETE, 0.4)
	arb.registrar_toque(6, B, T.ATAQUE, 0.9)
	_cruzar(arb, 1)
	_chao(arb, Vector3(0, 0, 9.6))
	_verificar_ponto(A, M.BOLA_FORA, "ataque de B fora no fundo de A")

	arb = _arbitro()
	_rally_com_posse_b(arb)
	_chao(arb, Vector3(5.2, 0, -4))
	_verificar_ponto(B, M.BOLA_FORA, "saque de A fora na lateral de B")


func test_bola_na_linha_e_dentro() -> void:
	var arb := _arbitro()
	_rally_com_posse_b(arb)
	_chao(arb, Vector3(4.53, 0, -9.02))
	_verificar_ponto(A, M.BOLA_NO_CHAO_DENTRO, "bola encostando na linha")


func test_fora_por_desvio_do_bloqueio_e_de_quem_tocou() -> void:
	var arb := _arbitro()
	_rally_com_posse_b(arb)
	arb.registrar_toque(5, B, T.MANCHETE, 0.5)
	arb.registrar_toque(6, B, T.TOQUE, 1.0)
	arb.registrar_toque(7, B, T.ATAQUE, 1.5)
	arb.registrar_toque(2, A, T.BLOQUEIO, 1.6) # bloqueio de A ainda do lado de B
	_chao(arb, Vector3(0, 0, -11))
	_verificar_ponto(B, M.BOLA_FORA, "bloqueio desviou para fora")


func test_ataque_na_rede_que_volta_diz_nao_passou() -> void:
	var arb := _arbitro()
	_rally_com_posse_b(arb)
	arb.registrar_toque(5, B, T.MANCHETE, 0.5)
	var b := _bola()
	b.posicao = Vector3(0, 2, -0.2)
	b.eventos = FisicaBola.Evento.TOCOU_REDE
	b.ponto_rede = Vector3(0.5, 2.0, 0)
	arb.processar_bola(b)
	_chao(arb, Vector3(0, 0, -1))
	_verificar_ponto(A, M.BOLA_NO_CHAO_DENTRO, "bateu na rede e caiu do próprio lado")
	if _pontos.size() > 0:
		verificar(_pontos[0]["desc"].contains("não passou"), "descrição diz que não passou")


func test_bola_na_rede_fora_da_antena_e_fora() -> void:
	var arb := _arbitro()
	_rally_com_posse_b(arb)
	arb.registrar_toque(5, B, T.MANCHETE, 0.4)
	arb.registrar_toque(6, B, T.ATAQUE, 0.9)
	var b := _bola()
	b.posicao = Vector3(4.7, 2, -0.2)
	b.eventos = FisicaBola.Evento.TOCOU_REDE
	b.ponto_rede = Vector3(4.7, 2.0, 0)
	arb.processar_bola(b)
	_verificar_ponto(A, M.BOLA_FORA, "rede fora da antena")


func test_bola_por_baixo_da_rede() -> void:
	var arb := _arbitro()
	_rally_com_posse_b(arb)
	arb.registrar_toque(5, B, T.MANCHETE, 0.5)
	_cruzar(arb, 1, false, 0.0, 1.0)
	_verificar_ponto(A, M.POR_BAIXO_DA_REDE, "por baixo da rede")


func test_poste_e_bola_fora() -> void:
	var arb := _arbitro()
	_rally_com_posse_b(arb)
	arb.registrar_toque(5, B, T.MANCHETE, 0.5)
	var b := _bola()
	b.posicao = Vector3(5.25, 1, -0.2)
	b.eventos = FisicaBola.Evento.TOCOU_POSTE
	arb.processar_bola(b)
	_verificar_ponto(A, M.BOLA_FORA, "poste")


# ---------------------------------------------------------------- Toques

func test_quatro_toques() -> void:
	var arb := _arbitro()
	_rally_com_posse_b(arb)
	var contagens: Array = []
	arb.toque_registrado.connect(func(_l: int, c: int) -> void: contagens.append(c))
	arb.registrar_toque(5, B, T.MANCHETE, 1.0)
	arb.registrar_toque(6, B, T.TOQUE, 2.0)
	arb.registrar_toque(7, B, T.MANCHETE, 3.0)
	verificar(arb.rally_ativo, "3 toques é legal")
	verificar_igual(contagens, [1, 2, 3], "contagem emitida")
	arb.registrar_toque(8, B, T.ATAQUE, 4.0)
	_verificar_ponto(A, M.QUATRO_TOQUES, "4 toques")


func test_bloqueio_nao_conta_toque() -> void:
	var arb := _arbitro()
	_rally_com_posse_b(arb)
	arb.registrar_toque(5, B, T.MANCHETE, 1.0)
	arb.registrar_toque(6, B, T.TOQUE, 2.0)
	arb.registrar_toque(7, B, T.ATAQUE, 3.0)
	_cruzar(arb, 1)
	arb.registrar_toque(2, A, T.BLOQUEIO, 3.2)
	arb.registrar_toque(3, A, T.MANCHETE, 4.0)
	arb.registrar_toque(4, A, T.TOQUE, 5.0)
	arb.registrar_toque(1, A, T.ATAQUE, 6.0)
	verificar(arb.rally_ativo, "bloqueio + 3 toques é legal")
	verificar_igual(arb.toques, 3, "bloqueio não entrou na conta")
	var cfg: ConfigRegras = REGRAS_4X4.duplicate()
	cfg.bloqueio_conta_toque = true
	arb = _arbitro(cfg)
	_rally_com_posse_b(arb)
	arb.registrar_toque(6, B, T.MANCHETE, 2.0)
	arb.registrar_toque(7, B, T.ATAQUE, 3.0)
	_cruzar(arb, 1)
	arb.registrar_toque(2, A, T.BLOQUEIO, 3.2)
	arb.registrar_toque(3, A, T.MANCHETE, 4.0)
	arb.registrar_toque(4, A, T.TOQUE, 5.0)
	arb.registrar_toque(1, A, T.ATAQUE, 6.0)
	_verificar_ponto(B, M.QUATRO_TOQUES, "com bloqueio contando: 4 toques")


func test_bloqueador_pode_tocar_de_novo() -> void:
	var arb := _arbitro()
	_rally_com_posse_b(arb)
	arb.registrar_toque(6, B, T.MANCHETE, 0.5)
	arb.registrar_toque(7, B, T.ATAQUE, 1.0)
	_cruzar(arb, 1)
	arb.registrar_toque(2, A, T.BLOQUEIO, 1.2)
	arb.registrar_toque(2, A, T.MANCHETE, 1.8)
	verificar(arb.rally_ativo, "bloqueador toca de novo depois do bloqueio")
	verificar_igual(arb.toques, 1, "conta como primeiro toque")


func test_dois_toques_e_excecao_do_primeiro_toque() -> void:
	var arb := _arbitro()
	_rally_com_posse_b(arb)
	arb.registrar_toque(5, B, T.MANCHETE, 1.0)
	arb.registrar_toque(5, B, T.MANCHETE, 1.1) # primeiro toque, ação única: permitido
	verificar(arb.rally_ativo, "contato duplo no primeiro toque é permitido")
	verificar_igual(arb.toques, 1, "contato duplo conta como 1")
	arb.registrar_toque(6, B, T.TOQUE, 2.0)
	arb.registrar_toque(6, B, T.TOQUE, 2.03) # simultâneo (dentro de 0,05 s)
	verificar(arb.rally_ativo, "contato simultâneo não é dois toques")
	arb.registrar_toque(6, B, T.TOQUE, 2.5)
	_verificar_ponto(A, M.DOIS_TOQUES, "levantador tocou duas vezes")


func test_dois_toques_no_primeiro_sem_excecao() -> void:
	var cfg: ConfigRegras = REGRAS_4X4.duplicate()
	cfg.permite_dois_toques_no_primeiro = false
	var arb := _arbitro(cfg)
	_rally_com_posse_b(arb)
	arb.registrar_toque(5, B, T.MANCHETE, 1.0)
	arb.registrar_toque(5, B, T.MANCHETE, 1.1)
	_verificar_ponto(A, M.DOIS_TOQUES, "sem exceção: contato duplo é falta")


func test_dois_toques_desligado() -> void:
	var cfg: ConfigRegras = REGRAS_4X4.duplicate()
	cfg.detectar_dois_toques = false
	var arb := _arbitro(cfg)
	_rally_com_posse_b(arb)
	arb.registrar_toque(5, B, T.MANCHETE, 1.0)
	arb.registrar_toque(5, B, T.TOQUE, 2.0)
	verificar(arb.rally_ativo, "detecção desligada")


func test_conducao() -> void:
	var arb := _arbitro()
	_rally_com_posse_b(arb)
	arb.registrar_toque(5, B, T.MANCHETE, 1.0, 0.03)
	arb.registrar_toque(6, B, T.TOQUE, 2.0, 0.10)
	verificar(arb.rally_ativo, "toque rápido é legal")
	arb.registrar_toque(7, B, T.TOQUE, 3.0, 0.25)
	_verificar_ponto(A, M.CONDUCAO, "bola segurada")


func test_contagem_zera_ao_cruzar() -> void:
	var arb := _arbitro()
	_rally_com_posse_b(arb)
	arb.registrar_toque(5, B, T.MANCHETE, 1.0)
	arb.registrar_toque(6, B, T.TOQUE, 2.0)
	arb.registrar_toque(7, B, T.ATAQUE, 3.0)
	_cruzar(arb, 1)
	verificar_igual(arb.lado_posse, A, "posse passou para A")
	verificar_igual(arb.toques, 0, "contagem zerou")
	arb.registrar_toque(1, A, T.MANCHETE, 4.0)
	arb.registrar_toque(2, A, T.TOQUE, 5.0)
	arb.registrar_toque(3, A, T.ATAQUE, 6.0)
	_cruzar(arb, -1)
	arb.registrar_toque(7, B, T.DEFESA, 7.0) # mesmo jogador que atacou antes: legal
	verificar(arb.rally_ativo, "rally continua")
	verificar_igual(arb.toques, 1, "B começa de novo")


# ---------------------------------------------------------------- Rede, invasão, fim do rally

func test_toque_na_rede_e_invasao() -> void:
	var arb := _arbitro()
	_rally_com_posse_b(arb)
	arb.registrar_toque_rede(B)
	_verificar_ponto(A, M.TOQUE_NA_REDE, "toque na rede")

	arb = _arbitro()
	_rally_com_posse_b(arb)
	verificar(not arb.registrar_invasao(A, 0.0), "pé em cima da linha não é invasão")
	verificar(arb.rally_ativo, "rally segue")
	verificar(arb.registrar_invasao(A, 0.1), "pé inteiro do outro lado")
	_verificar_ponto(B, M.INVASAO, "invasão")


func test_eventos_depois_do_ponto_sao_ignorados() -> void:
	var arb := _arbitro()
	_rally_com_posse_b(arb)
	_chao(arb, Vector3(0, 0, -4))
	_chao(arb, Vector3(0, 0, 4))
	arb.registrar_toque(5, B, T.MANCHETE, 5.0)
	arb.registrar_toque_rede(A)
	arb.registrar_invasao(B)
	arb.atualizar(100.0)
	verificar(not arb.rally_ativo, "rally encerrado")
	verificar_igual(_pontos.size(), 1, "só o primeiro ponto vale")


func test_arquivos_de_regras_carregam() -> void:
	var oficial: ConfigRegras = load("res://data/regras_oficiais.tres")
	verificar_igual(oficial.pontos_por_set, 25, "oficial: set de 25")
	verificar_igual(oficial.sets_para_vencer, 2, "oficial: melhor de 3")
	verificar_igual(REGRAS_4X4.pontos_por_set, 15, "4x4: set de 15")
	verificar_igual(REGRAS_4X4.max_toques, 3, "4x4: 3 toques")


## Bloqueio que desvia a bola para fora do PRÓPRIO lado: a bola seguia em jogo (o bloqueio é
## toque do time), então o ponto é do adversário de quem bloqueou.
func test_bloqueio_que_desvia_para_fora_do_proprio_lado_e_ponto_do_adversario() -> void:
	var arb := _arbitro()
	_rally_com_posse_b(arb)
	arb.registrar_toque(6, B, T.MANCHETE, 2.0)
	arb.registrar_toque(7, B, T.ATAQUE, 3.0)
	_cruzar(arb, 1)
	arb.registrar_toque(2, A, T.BLOQUEIO, 3.2)
	verificar(arb.rally_ativo, "bola segue em jogo depois do bloqueio")
	_chao(arb, Vector3(6.0, 0, 3.0))
	_verificar_ponto(B, M.BOLA_FORA, "bloqueio de A mandou para fora do lado de A")
	arb = _arbitro()
	_rally_com_posse_b(arb)
	arb.registrar_toque(6, B, T.MANCHETE, 2.0)
	arb.registrar_toque(7, B, T.ATAQUE, 3.0)
	_cruzar(arb, 1)
	arb.registrar_toque(2, A, T.BLOQUEIO, 3.2)
	_cruzar(arb, -1)
	_chao(arb, Vector3(6.0, 0, -3.0))
	_verificar_ponto(B, M.BOLA_FORA, "bloqueio de A mandou para fora do lado de B")


## Bola que passa por cima da fita (rolando na rede) para o outro lado e volta sem ninguém
## do outro time tocar: a contagem de toques NÃO zera (antes o time ganhava 3 toques novos).
func _rolar_pela_fita(arb: Arbitro, z: float) -> void:
	var b := _bola()
	b.posicao = Vector3(0.5, CFG_QUADRA.altura_rede + 0.1, z)
	b.eventos = FisicaBola.Evento.TOCOU_REDE
	b.ponto_rede = Vector3(0.5, CFG_QUADRA.altura_rede, 0.0)
	arb.processar_bola(b)


func test_bola_que_volta_pela_fita_nao_zera_os_toques() -> void:
	var arb := _arbitro()
	arb.iniciar_rally(B)
	arb.registrar_toque(5, B, T.SAQUE, 0.0)
	_cruzar(arb, 1)
	arb.registrar_toque(1, A, T.MANCHETE, 1.0)
	arb.registrar_toque(2, A, T.TOQUE, 2.0)
	_rolar_pela_fita(arb, -0.05)  # passou para o lado de B pela fita...
	verificar_igual(arb.lado_posse, B, "bola do lado de B: posse de B")
	_rolar_pela_fita(arb, 0.05)  # ...e voltou sem B tocar
	verificar_igual(arb.lado_posse, A, "voltou: posse de A")
	verificar_igual(arb.toques, 2, "A continua com 2 toques")
	arb.registrar_toque(3, A, T.ATAQUE, 3.0)
	verificar(arb.rally_ativo, "3º toque de A vale")
	arb.registrar_toque(1, A, T.MANCHETE, 3.5)
	_verificar_ponto(B, M.QUATRO_TOQUES, "4º toque de A depois da volta pela fita")


func test_saque_que_volta_pela_fita_continua_saque() -> void:
	var arb := _arbitro()
	arb.iniciar_rally(A)
	arb.registrar_toque(1, A, T.SAQUE, 0.0)
	_rolar_pela_fita(arb, -0.05)
	_rolar_pela_fita(arb, 0.05)
	arb.registrar_toque(2, A, T.MANCHETE, 1.0)
	_verificar_ponto(B, M.SAQUE_ERRADO, "time que sacou tocou o saque que voltou")
