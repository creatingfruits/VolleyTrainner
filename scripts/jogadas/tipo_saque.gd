## Parâmetros de um tipo de saque (por baixo, flutuante, viagem, por cima forte): faixa de velocidade
## pela força escolhida, zona ideal de força, giro, lançamento da bola, altura do
## contato e modelo de erro. Cada tipo tem um arquivo em data/saque_*.tres.
## As funções estáticas servem a interface (nome, descrição, zona dourada, km/h).
class_name TipoSaque
extends Resource

## FLUTUANTE: em pé, sem giro, a bola oscila no ar. POR_CIMA: em pé, forte, com giro leve.
enum Tipo { POR_BAIXO, FLUTUANTE, VIAGEM, POR_CIMA }

## Arquivo de dados de cada tipo (mesma ordem do enum).
const CAMINHOS: Array[String] = [
	"res://data/saque_por_baixo.tres",
	"res://data/saque_flutuante.tres",
	"res://data/saque_viagem.tres",
	"res://data/saque_por_cima.tres",
]
const KMH_POR_MS := 3.6

@export var nome := ""
## Uma linha curta para o jogador.
@export var descricao := ""

@export_group("Força e velocidade")
## Velocidade de saída (m/s) com força 0 e com força 1 (o meio é linear).
@export var vel_min := 10.0
@export var vel_max := 18.0
## Faixa de força "certa" (mostrada em dourado): dentro dela a bola vai perto do alvo.
@export var zona_ideal := Vector2(0.55, 0.8)
## Giro para frente (rotações/s). Zero = flutuante (a física aplica a flutuação).
@export var giro_rps := 0.0
## Folga mínima (m) sobre a fita da rede que o atleta procura com a força certa.
@export var folga_rede := 0.3
## Multiplicador da flutuação da bola (1 = física normal; flutuante de verdade = bem maior).
@export var fator_flutuacao := 1.0

@export_group("Lançamento da bola")
## Altura da mão que solta a bola, em fração da altura do atleta.
@export var fracao_altura_soltura := 0.62
## Distância (m) à frente do corpo onde a bola sai da mão.
@export var frente_soltura := 0.3
## Quanto (m) o ápice do lançamento fica acima do ponto de contato.
@export var altura_lancamento := 0.8

@export_group("Contato")
## true: bate com o braço estendido acima da cabeça (alcance); false: na altura da cintura.
@export var contato_acima_da_cabeca := true
## Altura do contato em fração da altura do atleta (só quando não é acima da cabeça).
@export var fracao_altura_contato := 0.5
## Quanto (m) o contato fica abaixo do alcance máximo da mão.
@export var recuo_alcance := 0.12
## Distância (m) à frente do corpo e para o lado da mão que bate.
@export var frente_contato := 0.3
@export var lateral_mao := 0.18
## Fração da impulsão máxima do atleta no salto (viagem = 1; em pé = 0).
@export var fracao_impulsao := 0.0
## Raio (m) em volta do ponto ideal: na borda a qualidade do contato chega ao mínimo.
@export var raio_tolerancia := 0.6
## Qualidade mínima: mesmo longe do ponto ideal a bola sai da mão.
@export var qualidade_minima := 0.15

@export_group("Erro")
## Desvio (m, desvio padrão) do ponto mirado com contato perfeito dentro da zona.
@export var erro_alvo := 0.3
## Desvio extra (m) do ponto mirado com contato de qualidade zero.
@export var erro_alvo_contato_ruim := 2.0
## Desvio extra (m) por unidade de força fora da zona ideal.
@export var erro_alvo_fora_zona := 3.0
## Erro do ângulo de saída (graus) com contato de qualidade zero.
@export var erro_elevacao := 3.0
## Erro do ângulo de saída (graus) por unidade de força fora da zona ideal.
@export var erro_elevacao_fora_zona := 6.0
## Variação da velocidade (fração, desvio padrão) com contato de qualidade zero (ou por
## unidade de força fora da zona); com contato perfeito na zona não varia.
@export var ruido_velocidade := 0.12


## Velocidade nominal (m/s) para a força 0–1.
func velocidade(forca: float) -> float:
	return lerpf(vel_min, vel_max, clampf(forca, 0.0, 1.0))


## Quanto a força ficou fora da zona ideal (0 dentro dela).
func fora_da_zona(forca: float) -> float:
	return maxf(zona_ideal.x - forca, 0.0) + maxf(forca - zona_ideal.y, 0.0)


func centro_zona() -> float:
	return (zona_ideal.x + zona_ideal.y) * 0.5


# ---------------- Acesso estático (interface) ----------------

static var _cache: Array[TipoSaque] = []


static func dados(tipo: int) -> TipoSaque:
	if _cache.is_empty():
		for c in CAMINHOS:
			_cache.append(load(c))
	return _cache[clampi(tipo, 0, _cache.size() - 1)]


static func quantidade() -> int:
	return CAMINHOS.size()


static func nome_de(tipo: int) -> String:
	return dados(tipo).nome


static func descricao_de(tipo: int) -> String:
	return dados(tipo).descricao


## Zona dourada de força (x = início, y = fim) do tipo.
static func zona_ideal_de(tipo: int) -> Vector2:
	return dados(tipo).zona_ideal


## Velocidade nominal em km/h para mostrar no medidor.
static func velocidade_kmh(tipo: int, forca: float) -> float:
	return dados(tipo).velocidade(forca) * KMH_POR_MS
