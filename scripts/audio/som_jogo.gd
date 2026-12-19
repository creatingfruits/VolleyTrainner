## Sons do jogo: um "banco" de tocadores reaproveitados (nada é criado a cada som).
## Todos os arquivos vêm de tools/gerar_sons.py (sintetizados, CC0) em assets/sons/<evento>_<n>.wav.
##
## Onde pôr na cena: como filho de algo DENTRO do SubViewport do mundo 3D (o que tem
## audio_listener_enable_3d = true), para os tocadores 3D e o ouvinte ficarem no mesmo mundo.
## Depois chame definir_ouvinte(<câmera/olhos do jogador>) e iniciar_ambiente().
class_name SomJogo
extends Node

# ------------------------------------------------------------------ eventos
const MANCHETE := &"manchete"
const TOQUE := &"toque"
const ATAQUE := &"ataque"
const SAQUE_FLUTUANTE := &"saque_flutuante"
const SAQUE_POR_BAIXO := &"saque_por_baixo"
const QUIQUE_CONCRETO := &"quique_concreto"
const BOLA_REDE := &"bola_rede"
const ANTENA := &"antena"
const BLOQUEIO := &"bloqueio"
const PASSOS := &"passos"
const PEIXINHO_QUEDA := &"peixinho_queda"
const APITO_CURTO := &"apito_curto"
const APITO_LONGO := &"apito_longo"
const CHAMADA_MINHA_M := &"chamada_minha_m"
const CHAMADA_MINHA_F := &"chamada_minha_f"
const INTERFACE_CLIQUE := &"interface_clique"
const INTERFACE_CONFIRMAR := &"interface_confirmar"
const PONTO := &"ponto"
const PONTO_PERDIDO := &"ponto_perdido"
const AMBIENTE := &"ambiente"
# Jogadas especiais (camadas por cima do som base do contato).
const FINTA := &"finta"
const ATAQUE_FORTE := &"ataque_forte"
const ATAQUE_FRACO := &"ataque_fraco"
const BLOQUEIO_PAREDAO := &"bloqueio_paredao"
const BLOQUEIO_TOQUE := &"bloqueio_toque"
const BLOQUEIO_QUEBRADO := &"bloqueio_quebrado"
const LEVANTAMENTO := &"levantamento"
const SEGUNDA := &"segunda"
const RECEPCAO_BOA := &"recepcao_boa"
const RECEPCAO_RUIM := &"recepcao_ruim"
const TORCIDA_PONTO_NOSSO := &"torcida_ponto_nosso"
const TORCIDA_PONTO_DELES := &"torcida_ponto_deles"
const TORCIDA_SWELL := &"torcida_swell"

# Categorias de volume.
const EFEITOS := &"efeitos"
const VOZ := &"voz"
const CAT_AMBIENTE := &"ambiente"
const INTERFACE := &"interface"

const PASTA := "res://assets/sons/"
const MAX_VARIACOES := 8

## Categoria de cada evento (o que não está aqui é "efeitos").
const CATEGORIA := {
	&"chamada_minha_m": &"voz",
	&"chamada_minha_f": &"voz",
	&"apito_curto": &"voz",
	&"apito_longo": &"voz",
	&"interface_clique": &"interface",
	&"interface_confirmar": &"interface",
	&"ponto": &"interface",
	&"ponto_perdido": &"interface",
	&"ambiente": &"ambiente",
	&"torcida_ponto_nosso": &"ambiente",
	&"torcida_ponto_deles": &"ambiente",
	&"torcida_swell": &"ambiente",
}

const EVENTOS: Array[StringName] = [
	&"manchete", &"toque", &"ataque", &"saque_flutuante", &"saque_por_baixo",
	&"quique_concreto", &"bola_rede", &"antena", &"bloqueio", &"passos", &"peixinho_queda",
	&"apito_curto", &"apito_longo", &"chamada_minha_m", &"chamada_minha_f",
	&"interface_clique", &"interface_confirmar", &"ponto", &"ponto_perdido", &"ambiente",
	&"finta", &"ataque_forte", &"ataque_fraco", &"bloqueio_paredao", &"bloqueio_toque",
	&"bloqueio_quebrado", &"levantamento", &"segunda", &"recepcao_boa", &"recepcao_ruim",
	&"torcida_ponto_nosso", &"torcida_ponto_deles", &"torcida_swell",
]

# --------------------------------------------------------------- ajustes
@export var tamanho_pool_3d := 16
@export var tamanho_pool_2d := 6
## Distância (m) em que o som 3D toca com o volume do arquivo; dobra a distância = −6 dB.
@export var distancia_referencia := 6.0
## Além disso não se ouve (a quadra inteira tem ~30 m com o entorno).
@export var distancia_maxima := 45.0
## Variação aleatória de altura (±) e de volume (±dB) a cada toque.
@export var variacao_pitch := 0.06
@export var variacao_db := 1.5
## Volume do som mais fraco (intensidade 0) em relação ao mais forte, em dB.
@export var faixa_intensidade_db := 18.0
@export var volume_ambiente_db := -8.0

## Jogadas especiais: qualidade (0–1) a partir da qual a recepção soa "boa" (senão "ruim"),
## e intensidades de cada camada (0–1) / folga de pitch por força do golpe.
const QUALIDADE_RECEPCAO_BOA := 0.6
const INTENSIDADE_FINTA := 0.7
const INTENSIDADE_LEVANTAMENTO := 0.75
const INTENSIDADE_SEGUNDA := 0.85
const INTENSIDADE_BLOQUEIO_TOQUE := 0.8
const INTENSIDADE_TORCIDA_NOSSA := 0.9
const INTENSIDADE_TORCIDA_DELES := 0.7
const INTENSIDADE_TORCIDA_BLOQUEIO := 0.6
## Cortada forte/fraca: a força 0..1 vira intensidade (mín–1) e pitch (±) do som.
const INTENSIDADE_ATAQUE_MIN := 0.5
const PITCH_FORCA := 0.08

var volume_geral := 1.0
var _volumes := {&"efeitos": 1.0, &"voz": 1.0, &"ambiente": 1.0, &"interface": 1.0}

var _streams := {}  # StringName -> Array[AudioStream]
var _pool_3d: Array[AudioStreamPlayer3D] = []
var _pool_2d: Array[AudioStreamPlayer] = []
var _vez_3d := 0
var _vez_2d := 0
var _ultima_variacao := {}  # evento -> índice, para não repetir o mesmo arquivo seguido
var _ambiente: AudioStreamPlayer
var _ouvinte: AudioListener3D
var _alvo_ouvinte: Node3D
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	_garantir()
	set_process(_alvo_ouvinte != null)


## Carrega os sons e cria os tocadores na primeira vez (depois dos @export aplicados).
func _garantir() -> void:
	if _ambiente != null:
		return
	_rng.randomize()
	_carregar_streams()
	_criar_pool()


## Saindo da cena (jogar de novo, menu, fim do app): para todos os tocadores. Tocador que
## sai da árvore ainda tocando deixa o "playback" preso no servidor de áudio (vazamento
## de ObjectDB que aparece no console a cada partida).
func _exit_tree() -> void:
	parar_tudo()


## Para todos os sons (efeitos, interface e ambiente).
func parar_tudo() -> void:
	for p in _pool_3d:
		p.stop()
	for q in _pool_2d:
		q.stop()
	if _ambiente != null:
		_ambiente.stop()


func _process(_delta: float) -> void:
	if _alvo_ouvinte != null and is_instance_valid(_alvo_ouvinte) and _alvo_ouvinte.is_inside_tree():
		_ouvinte.global_transform = _alvo_ouvinte.global_transform


# ------------------------------------------------------------------ API
## Toca um som 3D na posição dada. intensidade 0..1 (use intensidade_por_velocidade para a bola).
func tocar(evento: StringName, posicao: Vector3, intensidade := 1.0, pitch_extra := 1.0) -> AudioStreamPlayer3D:
	_garantir()
	var stream := _escolher(evento)
	if stream == null or not is_inside_tree():
		return null
	var p := _pegar_3d()
	p.stream = stream
	p.global_position = posicao
	p.pitch_scale = (1.0 + _rng.randf_range(-variacao_pitch, variacao_pitch)) * pitch_extra
	p.volume_db = _db(evento, intensidade)
	p.play()
	return p


## Toca um arquivo qualquer (ex.: frase de jogador) na posição dada, com o volume da categoria.
func tocar_stream(stream: AudioStream, posicao: Vector3, intensidade := 1.0, pitch := 1.0,
		categoria: StringName = EFEITOS) -> AudioStreamPlayer3D:
	_garantir()
	if stream == null or not is_inside_tree():
		return null
	var p := _pegar_3d()
	p.stream = stream
	p.global_position = posicao
	p.pitch_scale = pitch
	var lin: float = _volumes.get(categoria, 1.0) * volume_geral
	p.volume_db = -faixa_intensidade_db * (1.0 - clampf(intensidade, 0.0, 1.0)) + _linear_db(lin)
	p.play()
	return p


## Toca sem posição (interface, apito do árbitro "na cabeça", ponto).
func tocar_2d(evento: StringName, intensidade := 1.0, pitch_extra := 1.0) -> AudioStreamPlayer:
	_garantir()
	var stream := _escolher(evento)
	if stream == null or not is_inside_tree():
		return null
	var p := _pegar_2d()
	p.stream = stream
	p.pitch_scale = (1.0 + _rng.randf_range(-variacao_pitch, variacao_pitch) * 0.5) * pitch_extra
	p.volume_db = _db(evento, intensidade)
	p.play()
	return p


## Som extra de uma jogada especial (ver `Modo4x4.jogada_especial`), por cima do som base do contato.
## `forca` 0–1 do golpe (cortada), `qualidade` 0–1 do contato; `posicao` = onde estava a bola.
func tocar_jogada(tipo: StringName, posicao: Vector3, forca := 1.0, qualidade := 1.0) -> void:
	match tipo:
		&"finta":
			tocar(FINTA, posicao, INTENSIDADE_FINTA)
		&"cortada_forte":
			var f := clampf(forca, 0.0, 1.0)
			tocar(ATAQUE_FORTE, posicao, lerpf(INTENSIDADE_ATAQUE_MIN, 1.0, f),
				1.0 + (0.5 - f) * PITCH_FORCA)
		&"cortada_fraca":
			var f2 := clampf(forca, 0.0, 1.0)
			tocar(ATAQUE_FRACO, posicao, lerpf(INTENSIDADE_ATAQUE_MIN, 1.0, f2),
				1.0 + (0.5 - f2) * PITCH_FORCA)
		&"bloqueio_ponto":
			tocar(BLOQUEIO_PAREDAO, posicao, 1.0)
			tocar_2d(TORCIDA_SWELL, INTENSIDADE_TORCIDA_BLOQUEIO)
		&"bloqueio_toque", &"bola_no_corpo":
			tocar(BLOQUEIO_TOQUE, posicao, INTENSIDADE_BLOQUEIO_TOQUE)
		&"bloqueio_explorado":
			tocar(BLOQUEIO_TOQUE, posicao, 1.0)
			tocar_2d(TORCIDA_SWELL, INTENSIDADE_TORCIDA_BLOQUEIO)
		&"corte", &"meia":
			tocar(ATAQUE_FRACO, posicao, 0.8)
		&"bloqueio_quebrado":
			tocar(BLOQUEIO_QUEBRADO, posicao, 1.0)
		&"levantamento":
			tocar(LEVANTAMENTO, posicao, INTENSIDADE_LEVANTAMENTO)
		&"segunda":
			tocar(SEGUNDA, posicao, INTENSIDADE_SEGUNDA)
		&"recepcao":
			var q := clampf(qualidade, 0.0, 1.0)
			if q >= QUALIDADE_RECEPCAO_BOA:
				tocar(RECEPCAO_BOA, posicao, 0.5 + 0.5 * q)
			else:
				tocar(RECEPCAO_RUIM, posicao, 1.0 - 0.5 * q)


## Torcida reage ao ponto (nosso: palmas e festa; deles: lamento curto).
func tocar_torcida_ponto(nosso: bool) -> void:
	if nosso:
		tocar_2d(TORCIDA_PONTO_NOSSO, INTENSIDADE_TORCIDA_NOSSA)
	else:
		tocar_2d(TORCIDA_PONTO_DELES, INTENSIDADE_TORCIDA_DELES)


func iniciar_ambiente() -> void:
	_garantir()
	var lista: Array = _streams.get(AMBIENTE, [])
	if lista.is_empty() or not is_inside_tree():
		return
	var s := lista[0] as AudioStream
	if s is AudioStreamWAV:
		var w := s as AudioStreamWAV
		if w.loop_mode == AudioStreamWAV.LOOP_DISABLED:
			# Garantia caso o importador não leia o laço do arquivo.
			w.loop_mode = AudioStreamWAV.LOOP_FORWARD
			w.loop_begin = 0
			w.loop_end = int(w.get_length() * w.mix_rate)
	_ambiente.stream = s
	_ambiente.volume_db = volume_ambiente_db + _linear_db(_volumes[CAT_AMBIENTE] * volume_geral)
	if not _ambiente.playing:
		_ambiente.play()


func parar_ambiente() -> void:
	_garantir()
	_ambiente.stop()


## O ouvinte (AudioListener3D) passa a seguir este nó (olhos/câmera do jogador) a cada quadro.
func definir_ouvinte(no: Node3D) -> void:
	_garantir()
	_alvo_ouvinte = no
	set_process(no != null)
	if no != null and _ouvinte.is_inside_tree():
		_ouvinte.global_transform = no.global_transform
		_ouvinte.make_current()


func definir_volume(categoria: StringName, valor: float) -> void:
	_garantir()
	_volumes[categoria] = clampf(valor, 0.0, 1.0)
	if categoria == CAT_AMBIENTE and _ambiente.playing:
		_ambiente.volume_db = volume_ambiente_db + _linear_db(_volumes[CAT_AMBIENTE] * volume_geral)


func definir_volume_efeitos(v: float) -> void:
	definir_volume(EFEITOS, v)


func definir_volume_voz(v: float) -> void:
	definir_volume(VOZ, v)


func definir_volume_ambiente(v: float) -> void:
	definir_volume(CAT_AMBIENTE, v)


func definir_volume_interface(v: float) -> void:
	definir_volume(INTERFACE, v)


func definir_volume_geral(v: float) -> void:
	volume_geral = clampf(v, 0.0, 1.0)
	definir_volume(CAT_AMBIENTE, _volumes[CAT_AMBIENTE])


func volume(categoria: StringName) -> float:
	return _volumes.get(categoria, 1.0)


func quantidade_variacoes(evento: StringName) -> int:
	_garantir()
	return (_streams.get(evento, []) as Array).size()


func tamanho_pool() -> int:
	_garantir()
	return _pool_3d.size() + _pool_2d.size()


## Converte a velocidade da bola (m/s) em intensidade 0..1.
## ~3 m/s (toque leve) ≈ 0,15; ~12 m/s (manchete de saque) ≈ 0,5; ≥ 25 m/s (cortada) = 1.
static func intensidade_por_velocidade(v_mps: float) -> float:
	return clampf(sqrt(maxf(v_mps, 0.0) / 25.0), 0.0, 1.0)


# ------------------------------------------------------------- internos
func _carregar_streams() -> void:
	for ev in EVENTOS:
		var lista: Array[AudioStream] = []
		for i in range(1, MAX_VARIACOES + 1):
			var caminho := "%s%s_%d.wav" % [PASTA, ev, i]
			if not ResourceLoader.exists(caminho):
				break
			var s := load(caminho) as AudioStream
			if s != null:
				lista.append(s)
		_streams[ev] = lista


func _criar_pool() -> void:
	for i in tamanho_pool_3d:
		var p := AudioStreamPlayer3D.new()
		p.attenuation_model = AudioStreamPlayer3D.ATTENUATION_INVERSE_DISTANCE
		p.unit_size = distancia_referencia
		p.max_distance = distancia_maxima
		p.max_db = 3.0
		# Longe, o som fica um pouco abafado (o ar come os agudos).
		p.attenuation_filter_cutoff_hz = 7000.0
		p.attenuation_filter_db = -10.0
		p.doppler_tracking = AudioStreamPlayer3D.DOPPLER_TRACKING_DISABLED
		add_child(p)
		_pool_3d.append(p)
	for i in tamanho_pool_2d:
		var q := AudioStreamPlayer.new()
		add_child(q)
		_pool_2d.append(q)
	_ambiente = AudioStreamPlayer.new()
	add_child(_ambiente)
	_ouvinte = AudioListener3D.new()
	add_child(_ouvinte)


func _escolher(evento: StringName) -> AudioStream:
	var lista: Array = _streams.get(evento, [])
	if lista.is_empty():
		return null
	var i := _rng.randi_range(0, lista.size() - 1)
	if lista.size() > 1 and i == _ultima_variacao.get(evento, -1):
		i = (i + 1) % lista.size()
	_ultima_variacao[evento] = i
	return lista[i]


## Primeiro tocador livre; se todos estão ocupados, reaproveita o mais antigo (rodízio).
func _pegar_3d() -> AudioStreamPlayer3D:
	for k in _pool_3d.size():
		var p := _pool_3d[(_vez_3d + k) % _pool_3d.size()]
		if not p.playing:
			_vez_3d = (_vez_3d + k + 1) % _pool_3d.size()
			return p
	var r := _pool_3d[_vez_3d]
	_vez_3d = (_vez_3d + 1) % _pool_3d.size()
	return r


func _pegar_2d() -> AudioStreamPlayer:
	for k in _pool_2d.size():
		var p := _pool_2d[(_vez_2d + k) % _pool_2d.size()]
		if not p.playing:
			_vez_2d = (_vez_2d + k + 1) % _pool_2d.size()
			return p
	var r := _pool_2d[_vez_2d]
	_vez_2d = (_vez_2d + 1) % _pool_2d.size()
	return r


func _db(evento: StringName, intensidade: float) -> float:
	var cat: StringName = CATEGORIA.get(evento, EFEITOS)
	var lin: float = _volumes.get(cat, 1.0) * volume_geral
	var base := -faixa_intensidade_db * (1.0 - clampf(intensidade, 0.0, 1.0))
	return base + _linear_db(lin) + _rng.randf_range(-variacao_db, variacao_db)


static func _linear_db(v: float) -> float:
	return -80.0 if v <= 0.0001 else linear_to_db(v)
