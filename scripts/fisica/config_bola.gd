## Parâmetros físicos da bola de vôlei (valores oficiais/realistas).
## Tudo que a simulação (FisicaBola) usa vem daqui: nada de número solto no código.
## Unidades SI: metros, quilos, segundos, radianos.
class_name ConfigBola
extends Resource

@export_group("Bola e ambiente")
## Massa oficial FIVB: 260–280 g.
@export var massa := 0.27
## Circunferência oficial 65–67 cm → diâmetro ≈ 21 cm.
@export var diametro := 0.21
## Densidade do ar ao nível do mar, ~20 °C (kg/m³).
@export var densidade_ar := 1.2
@export var gravidade := 9.81
## Momento de inércia = fator × m × r². Casca esférica fina = 2/3.
@export var fator_inercia := 2.0 / 3.0

@export_group("Arrasto")
## Coeficiente de arrasto em velocidade baixa (regime subcrítico, Re < 2·10^5).
@export var cd_baixa_vel := 0.45
## Coeficiente depois da "crise do arrasto" (regime supercrítico).
@export var cd_alta_vel := 0.20
## Faixa de velocidade da crise do arrasto (Re ≈ 1,7–2,8·10^5 para bola de 21 cm).
## O Cd cai suavemente (smoothstep) de cd_baixa_vel para cd_alta_vel nessa faixa.
@export var v_crise_inicio := 12.0
@export var v_crise_fim := 20.0

@export_group("Efeito Magnus (giro)")
## C_L = coef_magnus × S, com S = r·|ω| / |v| (razão de giro). Literatura: C_L ≈ S para S pequeno.
@export var coef_magnus := 1.0
## Limite do coeficiente de sustentação (C_L satura perto de 0,3–0,4).
@export var cl_max := 0.35
## Perda de giro por segundo (fração). Bolas perdem poucos % de giro por segundo no ar.
@export var decaimento_giro := 0.1

@export_group("Flutuação (saque flutuante)")
## Coeficiente da força lateral irregular (mesma forma do arrasto: ½·ρ·A·C·|v|²).
## Medições de bolas sem giro: flutuações de ~0,05–0,1 do arrasto. 0 = sem flutuação.
@export var intensidade_flutuacao := 0.08
## Frequência base (Hz) do "balanço" da bola. Vários harmônicos suaves são somados.
@export var frequencia_flutuacao := 1.5
## Acima deste giro (rad/s) a flutuação some (≈1 volta/s já estabiliza a bola).
@export var giro_max_flutuacao := 6.0
## A flutuação é máxima dentro da faixa da crise do arrasto e cai até zero
## a esta distância (m/s) fora dela.
@export var margem_vel_flutuacao := 5.0

@export_group("Chão (concreto)")
## Coeficiente de restituição vertical (altura do quique ≈ e² × altura da queda).
@export var restituicao_chao := 0.65
## Atrito de deslizamento no quique (transforma velocidade em giro).
@export var atrito_chao := 0.5
## Desaceleração ao rolar = atrito_rolamento × gravidade.
@export var atrito_rolamento := 0.03
## Abaixo desta velocidade vertical (m/s) a bola para de quicar e passa a rolar.
@export var vel_min_quique := 0.4
## Abaixo desta velocidade (m/s) a bola rolando para.
@export var vel_parada := 0.05

@export_group("Rede, antenas e postes")
## A rede é macia: devolve pouca velocidade na direção dela.
@export var restituicao_rede := 0.15
## Fração da velocidade ao longo da rede perdida no toque.
@export var amortecimento_rede := 0.6
## Espessura usada na colisão da rede/fita (m).
@export var espessura_rede := 0.03
## Antena de fibra (dura, fina).
@export var restituicao_antena := 0.5
## Poste metálico.
@export var restituicao_poste := 0.6

@export_group("Integração")
## Passo fixo da simulação (s). 1/120 evita atravessar a rede e mantém precisão de ~1 cm.
@export var dt_fisica := 1.0 / 120.0
## Máximo de passos por quadro em avancar() (evita travar se o jogo engasgar).
@export var max_passos_por_quadro := 8
## Pequeno afastamento (m) após uma colisão, para a bola não ficar "dentro" do objeto.
@export var folga_colisao := 0.0001

@export_group("Mira (resolver lançamento)")
## Erro aceitável no ponto de queda (m).
@export var tolerancia_mira := 0.01
@export var max_iteracoes_mira := 40
## Passo (graus) da busca do ângulo de elevação.
@export var passo_elevacao_graus := 4.0
@export var elevacao_min_graus := -80.0
@export var elevacao_max_graus := 85.0
## Tempo máximo de voo simulado ao mirar/prever (s).
@export var tempo_max_voo := 8.0
## Altura mínima do ápice acima da origem/alvo em resolver_por_altura (m).
@export var folga_apice := 0.05


func raio() -> float:
	return diametro * 0.5


func area() -> float:
	return PI * raio() * raio()


func inercia() -> float:
	return fator_inercia * massa * raio() * raio()
