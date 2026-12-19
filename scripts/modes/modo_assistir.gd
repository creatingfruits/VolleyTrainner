## Modo "Assistir": os 8 atletas são bots (Sessao.autojogo) e o usuário voa com uma câmera livre
## pelo cenário. Monta a mesma partida do Jogo (Modo4x4), mas sem controles de jogo: só a câmera,
## o placar, a mensagem de ponto e o botão de sair. Ao fim da partida, recomeça sozinho.
## Como abrir: Sessao.modo_assistir = true; Sessao.autojogo = true;
## get_tree().change_scene_to_file("res://scenes/assistir.tscn") (o menu faz isso no botão ASSISTIR).
class_name JogoAssistir
extends Node

const COR_OURO := Color("d9b45a")

@export var quadra: ConfigQuadra = preload("res://data/quadra_oficial.tres")
@export var config_bola: ConfigBola = preload("res://data/bola_oficial.tres")
@export var atleta_cfg: ConfigAtleta = preload("res://data/atleta_jogador.tres")
@export var controles_cfg: ConfigControles = preload("res://data/controles_padrao.tres")
@export var grafico: ConfigGrafico = preload("res://data/grafico_padrao.tres")
@export var camera_cfg: ConfigCameraLivre = preload("res://data/config_camera_livre.tres")

var pipeline: PipelinePixel
var jogador: AtletaJogador  # só um corpo a mais em quadra (controlado por bot)
var bola: Bola
var modo: Modo4x4
var camera: CameraLivre
var tela: TelaAssistir
var som: SomJogo
var feedback: FeedbackJogo
var _camada: CanvasLayer
var _rotulo_msg: Label
var _tempo_msg := 0.0
var _dt_real := 0.0
var _ultimo_tick_us := 0
var _saindo := false


func _ready() -> void:
	# Garante os dois sinalizadores mesmo se a cena for aberta direto (testes, atalho).
	Sessao.modo_assistir = true
	Sessao.autojogo = true
	Sessao.carregar_preferencias()
	grafico = grafico.duplicate()
	grafico.fator_resolucao = Sessao.fator_resolucao()
	pipeline = PipelinePixel.new(grafico)
	add_child(pipeline)
	var mundo := pipeline.raiz_mundo()
	var cenario := ConstrutorCenario.new()
	cenario.quadra = quadra
	mundo.add_child(cenario)

	jogador = AtletaJogador.new()
	jogador.config = atleta_cfg
	jogador.controles = controles_cfg
	mundo.add_child(jogador)

	bola = Bola.new()
	bola.config_bola = config_bola
	bola.config_quadra = quadra
	bola.escala_visual = controles_cfg.escala_visual_bola
	bola.escala_por_metro = controles_cfg.escala_bola_por_metro
	bola.escala_max = controles_cfg.escala_bola_max
	mundo.add_child(bola)

	camera = CameraLivre.new(camera_cfg, quadra)
	camera.bola = bola
	mundo.add_child(camera)
	pipeline.seguir(camera, camera_cfg.fov)

	som = SomJogo.new()
	mundo.add_child(som)
	som.definir_ouvinte(camera)
	som.definir_volume_geral(Sessao.volume_geral)
	som.definir_volume_efeitos(Sessao.volume_efeitos)
	som.definir_volume_voz(Sessao.volume_voz)
	som.definir_volume_ambiente(Sessao.volume_ambiente)
	som.iniciar_ambiente()

	modo = Modo4x4.new()
	modo.som = som
	add_child(modo)
	modo.configurar(mundo, quadra, config_bola, jogador, bola)
	modo.conectar_sinais_bots()
	modo.mensagem.connect(_mostrar)
	modo.partida_acabou.connect(_ao_fim_da_partida)
	camera.atletas = modo.contexto.atletas

	_camada = CanvasLayer.new()
	add_child(_camada)
	tela = TelaAssistir.new(controles_cfg)
	_camada.add_child(tela)
	tela.vista_pedida.connect(_ao_pedir_vista)
	tela.sair.connect(_sair)
	feedback = FeedbackJogo.new()
	add_child(feedback)
	feedback.configurar(modo, jogador, bola, quadra, pipeline, mundo, _camada)
	feedback.placar_hud.definir_nomes("TIME A", "TIME B")
	# O FeedbackJogo pula o atleta "do jogador": aqui ele também é um bot e ganha o anel do time.
	var anel := AnelTime.new()
	jogador.add_child(anel)
	anel.configurar(DesenhoChao.COR_OURO, FeedbackJogo.SIGLAS[modo.contexto.papel(jogador)])
	if jogador.perfil != null:
		anel.configurar_humor(PerfilAtleta.nome_humor(jogador.perfil.humor), PerfilAtleta.cor_humor(jogador.perfil.humor))
	_rotulo_msg = Label.new()
	_rotulo_msg.add_theme_font_size_override("font_size", 26)
	_rotulo_msg.add_theme_color_override("font_color", COR_OURO)
	_rotulo_msg.add_theme_color_override("font_outline_color", Color("0d1222"))
	_rotulo_msg.add_theme_constant_override("outline_size", 6)
	_rotulo_msg.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_rotulo_msg.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_rotulo_msg.position.y = 90
	_rotulo_msg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_camada.add_child(_rotulo_msg)
	tela.mostrar_vista(camera.vista, camera.nome_vista())
	modo.iniciar()


func _process(delta: float) -> void:
	_dt_real = _delta_real()
	# Movimento e giro da câmera (joystick/WASD, arrasto, subir/descer).
	var c := tela.controles
	camera.mover(c.vetor_mover, tela.vertical(), _dt_real)
	camera.olhar(c.consumir_olhar())
	if tela.vista_atual != camera.vista or camera.vista == CameraLivre.Vista.SEGUIR_ATLETA:
		tela.mostrar_vista(camera.vista, camera.nome_vista())
	# Sem humano em quadra: as ajudas do jogador (anel do tempo etc.) ficam desligadas.
	feedback.atualizar(_dt_real, delta, false)
	_tempo_msg -= delta
	_rotulo_msg.modulate.a = clampf(_tempo_msg * 2.0, 0.0, 1.0)


func _ao_pedir_vista(v: int) -> void:
	camera.ir_para(v as CameraLivre.Vista)
	tela.mostrar_vista(camera.vista, camera.nome_vista())


func _mostrar(texto: String, duracao := 2.5) -> void:
	_rotulo_msg.text = texto
	_tempo_msg = duracao


func _ao_fim_da_partida(r: Dictionary) -> void:
	var vencedor := "TIME A" if r["vencedor"] == Modo4x4.LADO_JOGADOR else "TIME B"
	_mostrar("%s venceu! Nova partida em instantes..." % vencedor, camera_cfg.pausa_fim_partida)
	# Timer em tempo real (ignora o time_scale) ligado a um método: se a cena for trocada antes,
	# a conexão some junto com este nó (uma lambda podia rodar com o nó já liberado).
	get_tree().create_timer(camera_cfg.pausa_fim_partida, true, false, true).timeout.connect(_recomecar)


func _recomecar() -> void:
	if is_inside_tree() and not _saindo:
		get_tree().reload_current_scene()


func _sair() -> void:
	if _saindo:
		return
	_saindo = true
	Sessao.modo_assistir = false
	Sessao.autojogo = false
	if som != null:
		som.parar_ambiente()
	get_tree().change_scene_to_file("res://scenes/main.tscn")


## Tempo real desde o último quadro (o `delta` do _process encolhe se o time_scale mudar).
func _delta_real() -> float:
	var agora := Time.get_ticks_usec()
	var d := 0.0 if _ultimo_tick_us == 0 else float(agora - _ultimo_tick_us) / 1e6
	_ultimo_tick_us = agora
	return minf(d, 0.1)
