## Escolhas feitas no menu e levadas para a partida (sem autoload), e as configurações do
## jogador salvas no aparelho (user://config.cfg, seção "ajustes").
class_name Sessao
extends RefCounted

## Papel do jogador no 4x4 (ContextoJogo.Papel).
static var papel_jogador := 1  # PONTA_ESQUERDA
## 0 iniciante, 1 intermediário, 2 avançado
static var dificuldade := 1
static var regras_caminho := "res://data/regras_4x4.tres"
## Autojogo: o atleta do jogador também é controlado por um bot (testes e demonstração).
static var autojogo := false
## Modo "Assistir": os 8 atletas são bots e o usuário só controla uma câmera livre
## (cena res://scenes/assistir.tscn). Liga junto com `autojogo` (o menu faz isso).
static var modo_assistir := false

# ---------------- Configurações (menu CONFIGURAÇÕES e pausa) ----------------

## Ajudas visuais (anel do tempo e marcadores de alvo). Ligadas por padrão.
static var ajudas_visuais := true
## Qualidade gráfica: 0 leve (bateria/aparelho fraco), 1 equilibrada, 2 bonita.
static var qualidade := 1
## Efeitos de jogada (ondas, faíscas, confete, clarões).
static var efeitos_visuais := true
## Tremor da câmera nos impactos e pausa curta na cortada forte/bloqueio.
static var tremor_camera := true
## Câmera lenta na cortada e nos toques armados.
static var camera_lenta := true
## Balanço da cabeça ao correr/aterrissar (0 = câmera parada, 1 = normal).
static var balanco_camera := 1.0
## Volumes (0–1): geral, efeitos, vozes dos jogadores e torcida/ambiente.
static var volume_geral := 1.0
static var volume_efeitos := 1.0
static var volume_voz := 1.0
static var volume_ambiente := 1.0
## Sensibilidade do olhar (multiplica a padrão), inverter o eixo vertical e tamanho dos botões.
static var sensibilidade := 1.0
static var inverter_y := false
static var tamanho_botoes := 1.0
## Vibrar o aparelho nos impactos fortes e mostrar o contador de quadros por segundo.
static var vibracao := true
static var mostrar_fps := false
## Botões pequenos de golpe/força/finta e de altura do levantamento (modo avançado). Desligado,
## o golpe e a altura saem da mira (menos botões na tela).
static var botoes_avancados := false

## Onde as preferências ficam salvas no aparelho.
const ARQUIVO_CONFIG := "user://config.cfg"
const SECAO := "ajustes"
## Nome no arquivo -> variável (todas as preferências salvas).
const CHAVES := ["ajudas_visuais", "qualidade", "efeitos_visuais", "tremor_camera", "camera_lenta",
	"balanco_camera", "volume_geral", "volume_efeitos", "volume_voz", "volume_ambiente",
	"sensibilidade", "inverter_y", "tamanho_botoes", "vibracao", "mostrar_fps", "botoes_avancados"]
## Fator de resolução do visual pixelado por qualidade (maior = mais leve e mais pixelado).
const FATOR_RESOLUCAO_POR_QUALIDADE := [4, 3, 2]
const NOMES_QUALIDADE := ["LEVE", "EQUILIBRADA", "BONITA"]
## Valores de fábrica (botão "Restaurar padrão").
static var _padrao := {}


static func _guardar_padrao() -> void:
	if not _padrao.is_empty():
		return
	for k in CHAVES:
		_padrao[k] = _ler(k)


static func _ler(k: String) -> Variant:
	match k:
		"ajudas_visuais": return ajudas_visuais
		"qualidade": return qualidade
		"efeitos_visuais": return efeitos_visuais
		"tremor_camera": return tremor_camera
		"camera_lenta": return camera_lenta
		"balanco_camera": return balanco_camera
		"volume_geral": return volume_geral
		"volume_efeitos": return volume_efeitos
		"volume_voz": return volume_voz
		"volume_ambiente": return volume_ambiente
		"sensibilidade": return sensibilidade
		"inverter_y": return inverter_y
		"tamanho_botoes": return tamanho_botoes
		"vibracao": return vibracao
		"mostrar_fps": return mostrar_fps
		"botoes_avancados": return botoes_avancados
	return null


static func definir(k: String, v: Variant) -> void:
	match k:
		"ajudas_visuais": ajudas_visuais = bool(v)
		"qualidade": qualidade = clampi(int(v), 0, 2)
		"efeitos_visuais": efeitos_visuais = bool(v)
		"tremor_camera": tremor_camera = bool(v)
		"camera_lenta": camera_lenta = bool(v)
		"balanco_camera": balanco_camera = clampf(float(v), 0.0, 1.5)
		"volume_geral": volume_geral = clampf(float(v), 0.0, 1.0)
		"volume_efeitos": volume_efeitos = clampf(float(v), 0.0, 1.0)
		"volume_voz": volume_voz = clampf(float(v), 0.0, 1.0)
		"volume_ambiente": volume_ambiente = clampf(float(v), 0.0, 1.0)
		"sensibilidade": sensibilidade = clampf(float(v), 0.3, 2.5)
		"inverter_y": inverter_y = bool(v)
		"tamanho_botoes": tamanho_botoes = clampf(float(v), 0.7, 1.4)
		"vibracao": vibracao = bool(v)
		"mostrar_fps": mostrar_fps = bool(v)
		"botoes_avancados": botoes_avancados = bool(v)


static func carregar_preferencias() -> void:
	_guardar_padrao()
	var cfg := ConfigFile.new()
	cfg.load(ARQUIVO_CONFIG)
	for k in CHAVES:
		definir(k, cfg.get_value(SECAO, k, _padrao[k]))


static func salvar_preferencias() -> void:
	var cfg := ConfigFile.new()
	cfg.load(ARQUIVO_CONFIG)  # mantém as outras chaves
	for k in CHAVES:
		cfg.set_value(SECAO, k, _ler(k))
	cfg.save(ARQUIVO_CONFIG)


static func restaurar_padrao() -> void:
	_guardar_padrao()
	for k in CHAVES:
		definir(k, _padrao[k])


## Fator de resolução do visual pixelado para a qualidade escolhida.
static func fator_resolucao() -> int:
	return FATOR_RESOLUCAO_POR_QUALIDADE[qualidade]
