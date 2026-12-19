## Controles do jogador pela tela: botões que não podem travar ("ataca uma vez e o botão
## buga"), ações armadas (cortada, manchete, toque), bloqueio, escolhas do levantamento e saque.
## Os testes montam a cena REAL do jogo, o que só dá com a árvore de cenas pronta; por isso
## rodam num processo separado (tools/playtest/controles_cena.gd) e aqui só se confere o resultado.
extends CasoTeste

static var _resultados := {}  # teste -> PackedStringArray de falhas
static var _rodou := false
static var _saida := ""


static func _rodar_cena() -> void:
	if _rodou:
		return
	_rodou = true
	var saida := []
	var args := ["--headless", "--path", ProjectSettings.globalize_path("res://"),
		"-s", "res://tools/playtest/controles_cena.gd"]
	OS.execute(OS.get_executable_path(), args, saida, true)
	_saida = "\n".join(saida)
	for linha in _saida.split("\n"):
		var p := linha.split(" ", true, 2)
		if p.size() >= 3 and p[0] == "RESULTADO":
			_resultados[p[1]] = PackedStringArray()
		elif p.size() >= 3 and p[0] == "FALHA_MSG":
			_resultados.get_or_add(p[1], PackedStringArray()).append(p[2])


func _conferir(nome: String) -> void:
	_rodar_cena()
	if not _resultados.has(nome):
		falhas.append("o teste de cena não rodou (erro de script?): " + _saida.right(600))
		return
	for f in _resultados[nome]:
		falhas.append(f)


## Relato do dono: "ataca uma vez e o botão buga". Segurar/soltar ATAQUE tem que
## funcionar sempre, e nada pode ficar pendurado depois de aterrissar.
func test_ataque_responde_varias_vezes_seguidas() -> void:
	_conferir("test_ataque_responde_varias_vezes_seguidas")


## A cortada armada sai sozinha quando a bola passa pela mão; a câmera lenta liga no ar
## e desliga depois de aterrissar.
func test_cortada_armada_bate_sozinha_e_camera_lenta_volta() -> void:
	_conferir("test_cortada_armada_bate_sozinha_e_camera_lenta_volta")


## BUG: ponta que chega cedo e salta parado perto da rede para atacar o levantamento do
## PRÓPRIO time recebe BLOQUEIO no lugar da cortada (jogo.gd _perto_rede_parado só olha
## distância e passada). O bloqueio deveria depender de quem tem a bola.
func test_ataque_parado_na_rede_com_bola_nossa_nao_vira_bloqueio() -> void:
	_conferir("test_ataque_parado_na_rede_com_bola_nossa_nao_vira_bloqueio")


## BUG: carregar o salto freia o atleta para 35% da velocidade, então quem segura ATAQUE
## correndo nunca tem "passada" (salto_com_passada exige > 35% da vel. máxima).
func test_segurar_ataque_correndo_mantem_a_passada() -> void:
	_conferir("test_segurar_ataque_correndo_mantem_a_passada")


## BUG (dono): levantador andando de lado na rede saltava e o pulo virava cortada.
func test_bloqueio_andando_de_lado_na_rede() -> void:
	_conferir("test_bloqueio_andando_de_lado_na_rede")


func test_bloqueio_perto_da_rede_contra_ataque_adversario() -> void:
	_conferir("test_bloqueio_perto_da_rede_contra_ataque_adversario")


## BUG: ATAQUE apertado durante o peixinho arma a cortada (câmera lenta com o jogador
## caído até levantar) ou, perto da rede, troca o PEIXINHO por BLOQUEIO no meio do mergulho.
func test_ataque_durante_peixinho_nao_arma_cortada() -> void:
	_conferir("test_ataque_durante_peixinho_nao_arma_cortada")


## BUG: segurando ATAQUE (carregando) + PEIXINHO: ao cair, _ao_aterrissar zera _salto_de_ataque
## e soltar ATAQUE não solta mais o salto -> segurando_salto preso; SALTAR/ATAQUE param de responder.
func test_soltar_ataque_depois_do_peixinho_nao_trava_o_salto() -> void:
	_conferir("test_soltar_ataque_depois_do_peixinho_nao_trava_o_salto")


## BUG: se o rally acaba com o jogador no ar/carregando o salto de ataque, o reposicionamento
## (teleporte) não emite 'aterrissou' e _salto_de_ataque fica true: o próximo SALTAR vira
## cortada armada (câmera lenta) sem ninguém apertar ATAQUE.
func test_reposicionar_entre_rallies_limpa_salto_de_ataque() -> void:
	_conferir("test_reposicionar_entre_rallies_limpa_salto_de_ataque")


## Apertar tudo em qualquer momento (ponto, preparação, mergulho) não pode deixar o
## jogador travado: depois, ATAQUE e SALTAR funcionam e a câmera lenta está desligada.
func test_apertar_tudo_fora_de_hora_nao_trava() -> void:
	_conferir("test_apertar_tudo_fora_de_hora_nao_trava")


func test_manchete_armada_dispara_e_manda_para_o_levantador() -> void:
	_conferir("test_manchete_armada_dispara_e_manda_para_o_levantador")


## Apertar cedo demais não pode deixar nada armado para sempre (a janela expira).
func test_manchete_cedo_demais_expira() -> void:
	_conferir("test_manchete_cedo_demais_expira")


func test_levantamento_vai_para_a_opcao_e_altura_escolhidas() -> void:
	_conferir("test_levantamento_vai_para_a_opcao_e_altura_escolhidas")


func test_levantamento_livre_vai_para_onde_olha() -> void:
	_conferir("test_levantamento_livre_vai_para_onde_olha")


func test_levantamento_livre_pelo_lado_do_olhar() -> void:
	_conferir("test_levantamento_livre_pelo_lado_do_olhar")


func test_golpe_automatico_pela_mira() -> void:
	_conferir("test_golpe_automatico_pela_mira")


func test_segunda_bola_passa_para_o_outro_lado() -> void:
	_conferir("test_segunda_bola_passa_para_o_outro_lado")


## BUG: a escolha do levantamento (inclusive "2ª BOLA") só é zerada quando o JOGADOR toca;
## se um bot levantar no lugar dele, ela vale até o próximo toque do jogador, em outro rally
## (um toque de recepção pode ir para o outro lado).
func test_escolha_do_levantamento_nao_sobra_para_o_rally_seguinte() -> void:
	_conferir("test_escolha_do_levantamento_nao_sobra_para_o_rally_seguinte")


## BUG: o levantador que fez a recepção ainda vê os botões de levantamento e o TOQUE
## pulsando: levantar a própria bola = dois toques.
func test_nao_sugere_levantar_a_propria_recepcao() -> void:
	_conferir("test_nao_sugere_levantar_a_propria_recepcao")


func test_saque_do_jogador_passa_a_rede() -> void:
	_conferir("test_saque_do_jogador_passa_a_rede")


func test_pausa_e_configuracoes() -> void:
	_conferir("test_pausa_e_configuracoes")


func test_vozes_numa_partida() -> void:
	_conferir("test_vozes_numa_partida")


func test_bola_na_cabeca_recebe_de_toque() -> void:
	_conferir("test_bola_na_cabeca_recebe_de_toque")


func test_bola_baixa_continua_manchete() -> void:
	_conferir("test_bola_baixa_continua_manchete")


func test_hitbox_do_bloqueio() -> void:
	_conferir("test_hitbox_do_bloqueio")


func test_peixinho_joga_a_bola_para_cima() -> void:
	_conferir("test_peixinho_joga_a_bola_para_cima")
