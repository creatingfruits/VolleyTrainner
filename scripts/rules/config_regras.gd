## Regras do jogo (árbitro e placar). Tudo configurável por modo de jogo.
## Valores padrão = regras oficiais FIVB de quadra; os modos ajustam em data/regras_*.tres.
class_name ConfigRegras
extends Resource

@export_group("Toques")
## Máximo de toques por time antes de mandar a bola para o outro lado.
@export var max_toques := 3
## Regra oficial: o toque do bloqueio NÃO conta como um dos 3 toques.
@export var bloqueio_conta_toque := false
## Bloquear ou atacar o saque adversário é falta de quem recebe (regra oficial).
@export var bloqueio_ataque_de_saque_e_falta := true

@export_group("Dois toques")
@export var detectar_dois_toques := true
## Dois contatos do mesmo jogador dentro desta janela contam como um só (contato simultâneo).
@export var tolerancia_dois_toques_s := 0.05
## FIVB: no primeiro toque do time (recepção/defesa) o contato duplo é permitido numa única ação.
@export var permite_dois_toques_no_primeiro := true
## Janela de "uma única ação" para a exceção do primeiro toque.
@export var janela_acao_unica_s := 0.25

@export_group("Condução")
@export var detectar_conducao := true
## Contato mais longo que isto vira condução (bola "segurada"/carregada).
@export var tolerancia_conducao_s := 0.145

@export_group("Rede e invasão")
## Tocar a faixa da rede entre as antenas durante a jogada é falta.
@export var toque_na_rede_e_falta := true
## Pé que passa da linha central é falta quando passa INTEIRO; a margem é uma folga extra (m).
@export var invasao_e_falta := true
@export var margem_invasao_m := 0.0
## Raio do corpo do atleta no plano da rede (m): mais perto que isso do plano = encostou na rede.
@export var raio_corpo_rede_m := 0.17
## Meio comprimento do pé (m): a invasão só conta quando o pé INTEIRO passa da linha central.
@export var meio_pe_m := 0.13
## Quanto o corpo consegue passar da linha central (m) antes de ser travado (permite a invasão acontecer).
@export var passagem_maxima_linha_m := 0.35
## Folga extra (m) que mantém os bots longe da rede.
@export var folga_bot_rede_m := 0.03

@export_group("Saque")
## Tempo para sacar depois do apito (FIVB: 8 s). 0 desliga.
@export var saque_tempo_limite_s := 8.0
## Regra moderna: saque que toca a rede e passa vale.
@export var saque_na_rede_vale := true

@export_group("Bola na linha")
## Raio da marca da bola no chão: bola cujo centro cai até esta distância fora da linha
## ainda encosta na linha e é DENTRO (a linha faz parte da quadra).
@export var raio_marca_bola_m := 0.04

@export_group("Pontuação")
## Pontos para fechar um set normal (15 para treinos rápidos).
@export var pontos_por_set := 25
## Pontos do set de desempate (tie-break).
@export var pontos_tie_break := 15
## Sets para vencer a partida (1 = set único, 2 = melhor de 3, 3 = melhor de 5).
@export var sets_para_vencer := 1
## Vantagem mínima para fechar o set.
@export var diferenca_minima := 2

@export_group("Textos")
@export var nome_time_a := "seu time"
@export var nome_time_b := "adversário"
