## Dificuldade e estilo de um bot (cérebro). Tudo que muda entre iniciante,
## intermediário e avançado fica aqui (ver data/bot_*.tres).
class_name ConfigBot
extends Resource

enum PreferenciaBloqueio { SIMPLES, DUPLO, MISTO }

@export_group("Leitura e reação")
## Tempo (s) entre um contato na bola e o bot reagir a ele.
@export var tempo_reacao := 0.25
## Variação aleatória do tempo de reação (desvio, s).
@export var variacao_reacao := 0.05
## Erro (m) na leitura do ponto onde a bola vai chegar; diminui enquanto a bola voa.
@export var erro_leitura := 0.8
## Fração do erro de leitura que sobra no momento do contato (posicionamento imperfeito).
@export_range(0.0, 1.0, 0.01) var fracao_erro_residual := 0.12
## Bola que vai cair fora por mais que isso (m) é deixada (com o erro de leitura do bot).
@export var margem_bola_fora := 0.25

@export_group("Deslocamento")
## Fração da velocidade máxima que o bot usa no deslocamento normal.
@export_range(0.3, 1.0, 0.01) var fator_velocidade := 1.0
## Velocidade de giro do corpo (graus/s).
@export var vel_giro := 540.0
## Acima desta distância (m) o bot vira e corre de frente; abaixo, desloca de lado olhando a bola.
@export var distancia_correr := 2.5
## Chegar antes da bola (s) nas interceptações.
@export var margem_chegada := 0.12
## Quem não vai na bola sai de perto do ponto de contato do companheiro (m).
@export var distancia_afastar := 1.2
## Sem ninguém chamar a bola, cada bot reavalia quem vai nela a cada X s.
@export var tempo_reavaliar_chamada := 0.15
## Prende o bot no próprio lado da quadra (não invade).
@export var limitar_ao_proprio_lado := true

@export_group("Quem vai na bola")
## Custos extras (s) na escolha de quem pega a bola.
@export var penalidade_levantador_primeiro_toque := 0.5
@export var bonus_levantador_segundo_toque := 1.2
@export var bonus_libero := 0.15
## Ponta pegando bola do lado do outro ponta (por metro além do meio, normalizado).
@export var penalidade_fora_da_zona := 0.4

@export_group("Recepção e defesa")
## Bola alta e lenta no primeiro toque vai de toque (em vez de manchete).
@export var usar_toque_bola_alta := true
## Velocidade máxima (m/s) da bola para receber de toque.
@export var vel_max_toque_primeiro := 8.0
@export var usar_peixinho := true
## O peixinho começa quando faltar este tempo (s) para a bola chegar baixa.
@export var tempo_mergulho := 0.3

@export_group("Levantamento")
## Qualidade do passe: A acima de qualidade_passe_a, B acima de qualidade_passe_b, senão C.
@export_range(0.0, 1.0, 0.01) var qualidade_passe_a := 0.7
@export_range(0.0, 1.0, 0.01) var qualidade_passe_b := 0.4
## Pesos da distribuição (passe A usa todos; B só as pontas; C a ponta mais segura).
@export var peso_levantar_ponta_esquerda := 1.0
@export var peso_levantar_ponta_direita := 0.8
## Bola de fundo (o do meio ataca de trás da linha de 3 m). 0 desliga.
@export var peso_bola_fundo := 0.0
## Ápices usados para calcular o alvo (iguais aos do ConfigContato).
@export var apice_levantamento := 5.0
@export var apice_manchete := 4.6
## Atacante mais longe que isso (m) da posição de ataque não está pronto para receber.
@export var distancia_max_atacante_pronto := 6.5

@export_group("Ataque")
## Tendências (pesos) de direção do ataque.
@export var peso_diagonal := 1.0
@export var peso_paralela := 0.6
@export var peso_largada := 0.2
## "Explorar o bloqueio": bater na mão de fora do bloqueio para a bola sair.
@export var peso_explorar_bloqueio := 0.0
## 0 = sempre a jogada preferida; 1 = escolhe quase ao acaso.
@export_range(0.0, 1.0, 0.01) var variedade_jogadas := 0.5
## Disfarce dos sinais do corpo: 0 = corpo mostra a direção real do ataque (honesto);
## 1 = corpo aponta para outra direção (finta). Iniciante é honesto, avançado disfarça.
@export_range(0.0, 1.0, 0.01) var disfarce_sinais := 0.3
## Distância das linhas (m) para os alvos de ataque (menor = mais arriscado).
@export var margem_linhas_ataque := 0.8
## Carga do salto (0–1) na passada de ataque.
@export_range(0.0, 1.0, 0.01) var carga_salto_ataque := 0.8
## Carga mínima quando a passada está atrasada (passada rápida).
@export_range(0.0, 1.0, 0.01) var carga_minima_ataque := 0.15
## Fração do tempo de reação ao ler o levantamento do próprio levantador (o atacante já espera).
@export_range(0.2, 1.0, 0.01) var antecipacao_ataque := 0.5
## Quanto o atacante evita bater no lado coberto pelo bloqueio (0–1).
@export_range(0.0, 1.0, 0.01) var leitura_bloqueio := 0.5
## O olhar entrega o alvo real nos últimos X s antes da batida (sinal honesto final).
@export var tempo_olhar_alvo := 0.12

@export_group("Bloqueio")
@export var preferencia_bloqueio: PreferenciaBloqueio = PreferenciaBloqueio.MISTO
## Chance de bloqueio duplo no modo MISTO.
@export_range(0.0, 1.0, 0.01) var chance_bloqueio_duplo := 0.5
## O bloqueador solta o salto X s depois do salto do atacante.
@export var atraso_bloqueio := 0.12
## Erro de tempo do bloqueio (desvio, s).
@export var erro_tempo_bloqueio := 0.05
@export_range(0.0, 1.0, 0.01) var carga_salto_bloqueio := 0.8
## Distância da rede (m) onde o bloqueador se posiciona.
@export var distancia_rede_bloqueio := 0.45
## Só bloqueia se o ataque adversário for a menos disso (m) da rede.
@export var distancia_max_bloqueio := 2.2

@export_group("Saque")
## 0–1: mais agressivo = alvo mais perto das linhas e mais saque viagem.
@export_range(0.0, 1.0, 0.01) var agressividade_saque := 0.4
## Chance base de saque viagem (em salto); somada à agressividade.
@export_range(0.0, 1.0, 0.01) var chance_saque_viagem := 0.15
## Distância mínima (m) das linhas no alvo do saque com agressividade zero.
@export var margem_saque := 1.8
## Quanto atrás da linha de fundo (m) o sacador fica.
@export var recuo_saque_flutuante := 1.0
@export var recuo_saque_viagem := 3.0

@export_group("Execução")
## Técnica (0–1) que o jogo aplica no ConfigAtleta deste bot.
@export_range(0.0, 1.0, 0.01) var tecnica := 0.75
## Dispara a ação quando a bola for passar a menos desta fração do raio de contato.
@export_range(0.3, 1.0, 0.01) var fracao_raio_disparo := 0.95
