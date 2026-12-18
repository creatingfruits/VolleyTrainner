## Escolhas feitas no menu e levadas para a partida (sem autoload).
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
## Ajudas visuais (anel do tempo e marcadores de alvo). Ligadas por padrão; o jogador pode desligar no menu.
static var ajudas_visuais := true
## Onde as preferências ficam salvas no aparelho.
const ARQUIVO_CONFIG := "user://config.cfg"


static func carregar_preferencias() -> void:
	var cfg := ConfigFile.new()
	cfg.load(ARQUIVO_CONFIG)
	ajudas_visuais = cfg.get_value("ajustes", "ajudas_visuais", true)


static func salvar_preferencias() -> void:
	var cfg := ConfigFile.new()
	cfg.load(ARQUIVO_CONFIG)  # mantém as outras chaves
	cfg.set_value("ajustes", "ajudas_visuais", ajudas_visuais)
	cfg.save(ARQUIVO_CONFIG)
