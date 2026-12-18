## Câmera livre do modo "Assistir": voa pelo cenário (mover/subir/olhar), vai para vistas
## predefinidas com transição suave e pode seguir a bola ou um atleta.
## É só um Node3D: o PipelinePixel copia a posição e a rotação dele (pipeline.seguir(camera)).
class_name CameraLivre
extends Node3D

enum Vista { LIVRE, ARQUIBANCADA, ATRAS_A, ATRAS_B, AEREA, SEGUIR_BOLA, SEGUIR_ATLETA }
const NOMES := {Vista.LIVRE: "Câmera livre", Vista.ARQUIBANCADA: "Arquibancada",
	Vista.ATRAS_A: "Atrás do time A", Vista.ATRAS_B: "Atrás do time B", Vista.AEREA: "Vista aérea",
	Vista.SEGUIR_BOLA: "Seguindo a bola", Vista.SEGUIR_ATLETA: "Seguindo atleta"}

var cfg: ConfigCameraLivre
var quadra: ConfigQuadra
var vista := Vista.ARQUIBANCADA
## Quem seguir: a bola e a lista de atletas (o toque em ATLETA passa para o próximo).
var bola: Bola
var atletas: Array = []
var indice_atleta := 0

var yaw := 0.0
var pitch := -10.0
var _pos_alvo := Vector3.ZERO
var _yaw_alvo := 0.0
var _pitch_alvo := -10.0
var _lado_arquibancada := 1.0


func _init(config: ConfigCameraLivre, q: ConfigQuadra) -> void:
	cfg = config
	quadra = q


func _ready() -> void:
	ir_para(Vista.ARQUIBANCADA)
	position = _pos_alvo
	yaw = _yaw_alvo
	pitch = _pitch_alvo
	_aplicar()


## Muda para uma vista predefinida (ou modo de seguir). Repetir ARQUIBANCADA troca de lado
## e repetir SEGUIR_ATLETA passa para o próximo atleta.
func ir_para(v: Vista) -> void:
	if v == vista and v == Vista.ARQUIBANCADA:
		_lado_arquibancada = -_lado_arquibancada
	if v == vista and v == Vista.SEGUIR_ATLETA and not atletas.is_empty():
		indice_atleta = (indice_atleta + 1) % atletas.size()
	vista = v
	var meia_l := quadra.meia_largura()
	var meio_c := quadra.meio_comprimento()
	match v:
		Vista.ARQUIBANCADA:
			_olhar_de(Vector3(_lado_arquibancada * (meia_l + cfg.recuo_lateral), cfg.altura_lateral, 0.0),
				Vector3(0, 1.2, 0))
		Vista.ATRAS_A:
			_olhar_de(Vector3(0, cfg.altura_fundo, meio_c + cfg.recuo_fundo), Vector3(0, 1.5, -2.0))
		Vista.ATRAS_B:
			_olhar_de(Vector3(0, cfg.altura_fundo, -meio_c - cfg.recuo_fundo), Vector3(0, 1.5, 2.0))
		Vista.AEREA:
			_olhar_de(Vector3(0, cfg.altura_aerea, cfg.desloque_aerea), Vector3.ZERO)


## Nome da vista atual (para mostrar na tela).
func nome_vista() -> String:
	if vista == Vista.SEGUIR_ATLETA and not atletas.is_empty():
		return "%s %d" % [NOMES[vista], indice_atleta + 1]
	return NOMES[vista]


## Anda (entrada: x = direita, y = trás, como o joystick) e sobe/desce (-1..1).
## Qualquer movimento manual sai das vistas fixas (a da bola continua olhando para ela).
func mover(entrada: Vector2, vertical: float, dt: float) -> void:
	if entrada == Vector2.ZERO and vertical == 0.0:
		return
	_sair_do_seguir_atleta()
	if vista != Vista.SEGUIR_BOLA:
		vista = Vista.LIVRE
	var plano := Basis(Vector3.UP, deg_to_rad(_yaw_alvo))
	var d := plano * Vector3(entrada.x, 0.0, entrada.y) * cfg.velocidade \
		+ Vector3.UP * vertical * cfg.velocidade_vertical
	_pos_alvo += d * dt
	_limitar()


## Gira a visão (pixels arrastados na tela).
func olhar(pixels: Vector2) -> void:
	if pixels == Vector2.ZERO:
		return
	_sair_do_seguir_atleta()
	if vista != Vista.SEGUIR_BOLA:
		vista = Vista.LIVRE
	_yaw_alvo -= pixels.x * cfg.sensibilidade
	_pitch_alvo = clampf(_pitch_alvo - pixels.y * cfg.sensibilidade, -cfg.pitch_max, cfg.pitch_max)


func _sair_do_seguir_atleta() -> void:
	if vista == Vista.SEGUIR_ATLETA:
		vista = Vista.LIVRE


func _process(dt: float) -> void:
	_atualizar_seguir()
	var kp := 1.0 - exp(-cfg.suavizacao_pos * dt)
	var kg := 1.0 - exp(-cfg.suavizacao_giro * dt)
	position = position.lerp(_pos_alvo, kp)
	yaw = lerp_angle(deg_to_rad(yaw), deg_to_rad(_yaw_alvo), kg) * 180.0 / PI
	pitch = lerpf(pitch, _pitch_alvo, kg)
	_aplicar()


func _aplicar() -> void:
	rotation = Vector3(deg_to_rad(pitch), deg_to_rad(yaw), 0.0)


func _atualizar_seguir() -> void:
	match vista:
		Vista.SEGUIR_BOLA:
			if bola != null and bola.ativa and bola.visible:
				var f := bola.fisica
				_mirar(f.posicao + f.velocidade * cfg.antecipar_bola)
		Vista.SEGUIR_ATLETA:
			var a := _atleta_atual()
			if a != null:
				var p := a.posicao_fisica()
				# Fica atrás do atleta (do lado do fundo do time dele), olhando para a rede.
				var atras := Vector3(0, 0, signf(p.z) if p.z != 0.0 else 1.0)
				_pos_alvo = p + atras * cfg.seguir_atras + Vector3.UP * cfg.seguir_altura
				_limitar()
				_mirar(p + Vector3.UP * cfg.altura_olhar_atleta)


func _atleta_atual() -> Atleta:
	if atletas.is_empty():
		return null
	var a: Atleta = atletas[indice_atleta % atletas.size()]
	return a if is_instance_valid(a) else null


## Gira (suavemente, pelo alvo) para olhar um ponto do mundo.
func _mirar(ponto: Vector3) -> void:
	var d := ponto - _pos_alvo
	if d.length() < 0.01:
		return
	_yaw_alvo = rad_to_deg(atan2(-d.x, -d.z))
	_pitch_alvo = clampf(rad_to_deg(asin(d.y / d.length())), -cfg.pitch_max, cfg.pitch_max)


func _olhar_de(pos: Vector3, alvo: Vector3) -> void:
	_pos_alvo = pos
	var d := alvo - pos
	_yaw_alvo = rad_to_deg(atan2(-d.x, -d.z))
	_pitch_alvo = rad_to_deg(asin(d.y / d.length()))


func _limitar() -> void:
	_pos_alvo.x = clampf(_pos_alvo.x, -cfg.limite_horizontal.x, cfg.limite_horizontal.x)
	_pos_alvo.z = clampf(_pos_alvo.z, -cfg.limite_horizontal.y, cfg.limite_horizontal.y)
	_pos_alvo.y = clampf(_pos_alvo.y, cfg.altura_min, cfg.altura_max)
