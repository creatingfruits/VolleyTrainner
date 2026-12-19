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
## No 1º toque, chama a bola se o próprio custo (s) estiver até isso acima do melhor.
@export var margem_chamada := 0.25
## Prende o bot no próprio lado da quadra (não invade).
@export var limitar_ao_proprio_lado := true

@export_group("Quem vai na bola")
## Custos extras (s) na escolha de quem pega a bola.
@export var penalidade_levantador_primeiro_toque := 0.5
@export var bonus_levantador_segundo_toque := 1.2
@export var bonus_libero := 0.15
## Bônus (s) para o líbero levantar quando o levantador recebeu a primeira bola.
@export var bonus_libero_levanta := 0.6
## Ponta pegando bola do lado do outro ponta (por metro além do meio, normalizado).
@export var penalidade_fora_da_zona := 0.4

## Ajudar o jogador humano: se ele não chamar "MINHA!" até 'prazo_ajuda_humano' s depois do
## último contato, os bots também vão nas bolas da zona dele.
@export var ajudar_humano := true
@export var prazo_ajuda_humano := 0.2
## O humano "está indo" na bola se anda nessa velocidade (m/s) ou mais na direção dela (ou se chamou "MINHA!").
@export var vel_humano_indo := 1.8
## Humano que chamou/está indo mas não chega a tempo (folga em s): os bots assumem a bola.
@export var folga_humano_alcance := 0.15
## Socorro: faltando menos que isto (s) para a bola chegar e o humano ainda não apertou nada,
## um bot que alcança assume (a bola não cai com todo mundo parado esperando o jogador).
@export var prazo_humano_armar := 0.4
## Líbero pode atacar? false = regra do líbero (não ataca acima da rede nem da zona de frente;
## ainda joga bola de graça por baixo).
@export var libero_ataca := false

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
## O humano só é opção de levantamento se estiver a menos disso (m) do ponto de ataque dele
## (se ele não chegar, os bots salvam a bola). Generoso: o jogo é para o jogador atacar.
@export var distancia_max_humano_pronto := 7.0
## Multiplica o peso do jogador humano na distribuição (é um treino: ele precisa de bolas).
@export var peso_levantar_humano := 1.6
## Atacante que pediu a bola ("BOLA!" ou correndo para a rede): o peso dele é multiplicado por isto.
@export var peso_pedido_bola := 6.0
## O pedido de bola vale por este tempo (s), se o time não levantar antes.
@export var duracao_pedido_bola := 2.5
## Distribuição do jogo: quanto o levantador evita repetir sempre o mesmo atacante
## (0 = ignora; 1 = alterna bastante). Usa os levantamentos recentes do time.
@export_range(0.0, 2.0, 0.01) var equilibrio_distribuicao := 0.6
## A cada levantamento, os anteriores passam a pesar isto (memória curta do levantador).
@export_range(0.0, 1.0, 0.01) var decaimento_distribuicao := 0.8
## Bola de fundo (pipe): quem ataca saindo de trás da linha de 3 m (o líbero se libero_ataca;
## senão uma ponta). Só com passe A. 0 desliga.
@export var peso_bola_fundo := 0.0
## Ápices usados para calcular o alvo (iguais aos do ConfigContato).
@export var apice_levantamento := 5.0
@export var apice_manchete := 4.6
## Atacante mais longe que isso (m) da posição de ataque não está pronto para receber.
@export var distancia_max_atacante_pronto := 6.5

## Levantamento para o jogador humano: quanto (0–1) a bola é puxada para a faixa onde ele está,
## margem da lateral (m) e ápice extra (m) para dar tempo da passada.
@export_range(0.0, 1.0, 0.01) var puxar_levantamento_humano := 0.6
@export var margem_levantamento_humano := 0.6
@export var apice_extra_humano := 0.4

@export_group("Levantador criativo")
## Ápices (m) das alturas de levantamento: rápida/baixa, média e alta.
@export var apice_rapida := 4.1
@export var apice_media := 5.0
@export var apice_alta := 5.6
## Pesos de cada altura quando o passe é A (perfeito). Passe B usa média/alta; passe C só alta.
@export var peso_altura_rapida := 0.5
@export var peso_altura_media := 1.0
@export var peso_altura_alta := 0.4
## Bola rápida só se o atacante está a menos disso (m) do ponto de ataque (já pronto na rede).
@export var distancia_max_levantamento_rapido := 2.8
## Quanto o levantador foge do bloqueio adversário ao escolher a ponta (0 = ignora, 1 = evita).
@export_range(0.0, 1.0, 0.01) var fuga_bloqueio := 0.5
## Chance de olhar o bloqueio só na hora do toque e trocar de ponta (decisão tardia).
@export_range(0.0, 1.0, 0.01) var chance_decisao_tardia := 0.3
## Chance de o levantador virar o corpo para o lado contrário do levantamento (de costas / sem olhar).
@export_range(0.0, 1.0, 0.01) var chance_levantar_enganando := 0.25
## Quanto atrás da linha de ataque (m) a bola de fundo é batida.
@export var recuo_pipe := 0.6
## Folga extra (m) de profundidade para o ataque de fundo ser considerado viável.
@export var folga_ataque_de_fundo := 1.0
## Bola de segunda: chance base de o levantador (ou ponta no 2º toque) mandar a bola para o outro lado.
@export_range(0.0, 1.0, 0.01) var chance_segunda := 0.0
## Só tenta a segunda a menos desta distância (m) da rede e com passe de qualidade mínima.
@export var distancia_max_segunda := 1.8
@export_range(0.0, 1.0, 0.01) var qualidade_minima_segunda := 0.6
## Ápice (m) da bola de segunda (baixo para não dar tempo de bloquear/defender).
@export var apice_segunda := 3.4
## Combinação: chance de o outro ponta também atacar (isca) para prender o bloqueio (passe A).
@export_range(0.0, 1.0, 0.01) var chance_combinacao := 0.0
## Quanto o bloqueio adversário "morde" a isca (0 = ignora, 1 = sempre).
@export_range(0.0, 1.0, 0.01) var chance_morder_isca := 0.4
## Atacante só está pronto para a combinação se estiver a menos disso (m) do ponto de ataque.
@export var distancia_max_isca := 4.5

@export_group("Jogadas combinadas")
## Variações do ponto de ataque escolhidas pelo levantador (passe A/B): bola na ponta,
## bola de meia (mais para dentro) e bola de tempo (rápida colada no levantador, na frente
## ou nas costas). Pesos relativos; 0 desliga a variação.
@export var peso_jogada_ponta := 1.0
@export var peso_jogada_meia := 0.0
@export var peso_jogada_tempo := 0.0
## Bola "chutada": levantamento rápido e tenso para a ponta, perto da antena (passe A/B, atacante
## já perto do ponto). Peso relativo, ápice (m) e quanto (m) da lateral ela desce.
@export var peso_jogada_chutada := 0.0
@export var apice_chutada := 4.3
@export var recuo_lateral_chutada := 0.5
## Quanto (m) a bola de meia entra da ponta para o meio da rede.
@export var deslocamento_meia := 1.5
## Distância (m) do levantador ao ponto da bola de tempo (na frente ou nas costas dele).
@export var distancia_tempo_levantador := 1.3
## Só dá bola de tempo para quem está a menos disso (m) do ponto (precisa chegar rápido).
@export var distancia_max_tempo := 4.2
## Na combinação, chance de a isca correr a bola de tempo no meio (em vez de atacar na ponta dela).
@export_range(0.0, 1.0, 0.01) var chance_isca_no_tempo := 0.0
## Onde o atacante espera a bola: este tanto (m) atrás do ponto de ataque (início da passada).
@export var recuo_inicio_passada := 2.2
## O levantamento "é da jogada" se desce a menos disso (m) do ponto combinado.
@export var raio_ponto_jogada := 2.5

@export_group("Opções de ataque")
## Das largadas planejadas, fração que vira finta (ataque com finta: toque macio por cima do
## bloqueio, em vez do toque no ar).
@export_range(0.0, 1.0, 0.01) var chance_finta := 0.0
## Pesos da força do ataque (suave/média/forte).
@export var peso_forca_suave := 0.0
@export var peso_forca_media := 0.0
@export var peso_forca_forte := 1.0
## Chances de efeito: de lado (fugir das mãos do bloqueio) e para baixo (mergulha atrás do bloqueio).
@export_range(0.0, 1.0, 0.01) var chance_efeito_lado := 0.0
@export_range(0.0, 1.0, 0.01) var chance_efeito_baixo := 0.0
## Golpes: corte (ângulo fechado e curto, contra bloqueio na diagonal) e meia (roll shot por
## cima do bloqueio, contra defesa recuada). Explorar o bloqueio vem do tipo de ataque.
@export_range(0.0, 1.0, 0.01) var chance_golpe_corte := 0.0
@export_range(0.0, 1.0, 0.01) var chance_golpe_meia := 0.0
## Velocidade máxima da cortada dos bots deste nível (km/h).
@export var ataque_kmh := 80.0
## Defensor de fundo mais perto da rede que isso (m) conta como "defesa adiantada".
@export var profundidade_defesa_adiantada := 4.5

@export_group("Ataque")
## Tendências (pesos) de direção do ataque.
@export var peso_diagonal := 1.0
@export var peso_paralela := 0.6
@export var peso_largada := 0.2
## "Explorar o bloqueio": bater na mão de fora do bloqueio para a bola sair.
@export var peso_explorar_bloqueio := 0.0
## 0 = sempre a jogada preferida; 1 = escolhe quase ao acaso.
@export_range(0.0, 1.0, 0.01) var variedade_jogadas := 0.5
## Disfarce dos sinais do corpo: chance (0–1) de o corpo (ângulo da passada, ombro e olhar)
## apontar para outra direção (finta). 0 = sempre honesto (iniciante); avançado finta mais.
@export_range(0.0, 1.0, 0.01) var disfarce_sinais := 0.3
## Na finta, quanto o corpo aponta para a isca (0 = direção real, 1 = isca).
@export_range(0.0, 1.0, 0.01) var forca_finta := 0.85
## Quanto o ângulo da passada segue o sinal do ataque (0 = sempre reto para a rede).
@export_range(0.0, 1.0, 0.01) var angulo_passada_sinal := 0.9
## Distância das linhas (m) para os alvos de ataque (menor = mais arriscado).
@export var margem_linhas_ataque := 0.8
## Alcance extra (m) do braço no ataque dos bots (o jogador tem o dele em ConfigControles):
## o braço ajusta um pouco no ar quando a decolagem sai fora do lugar.
@export var alcance_extra_ataque_bot := 0.22
## Tempo (s) da pisada/carga do salto dos bots e fração da velocidade que sobra agachado
## (o humano usa os valores do atleta_jogador.tres).
@export var tempo_carga_bot := 0.28
@export_range(0.1, 1.0, 0.01) var fator_vel_carregando_bot := 0.6
## Carga do salto (0–1) na passada de ataque.
@export_range(0.0, 1.0, 0.01) var carga_salto_ataque := 0.8
## Distância mínima (m) da rede para decolar no ataque (levantamento colado na rede).
@export var distancia_min_rede_decolagem := 0.3
## Comprimento (m) da passada: o atacante espera a esta distância da decolagem e corre.
@export var comprimento_passada := 2.2
## Fração da velocidade máxima na chegada da passada.
@export_range(0.3, 1.0, 0.01) var fracao_vel_passada := 0.95
## Folga (s): começa a passada um pouco antes do último instante possível.
@export var folga_passada := 0.05
## Giro máximo (graus) do corpo em relação à corrida durante a passada (antes da revelação).
@export var giro_max_corpo_passada := 40.0
## Velocidade de corrida da passada usada nas contas de tempo (fração da máxima de frente).
@export_range(0.5, 1.0, 0.01) var fracao_vel_corrida_passada := 0.95
## O corpo mostra a direção do ataque (sinal, honesto ou disfarçado) só nos últimos X s.
@export var tempo_revelar_direcao := 0.3
## Carga mínima quando a passada está atrasada (passada rápida).
@export_range(0.0, 1.0, 0.01) var carga_minima_ataque := 0.45
## Fração do erro de leitura ao ler o levantamento do próprio time (bola mais previsível).
@export_range(0.0, 1.0, 0.01) var fator_erro_levantamento := 0.5
## A leitura do levantamento fica "pronta" (erro residual) X s antes da batida (na decolagem).
@export var antecedencia_erro_ataque := 0.35
## Fração do tempo de reação ao ler o levantamento do próprio levantador (o atacante já espera).
@export_range(0.2, 1.0, 0.01) var antecipacao_ataque := 0.35
## Quanto o atacante evita bater no lado coberto pelo bloqueio (0–1).
@export_range(0.0, 1.0, 0.01) var leitura_bloqueio := 0.5
## O olhar entrega o alvo real nos últimos X s antes da batida (sinal honesto final).
@export var tempo_olhar_alvo := 0.12

@export_group("Leitura da defesa adversária")
## Quantos alvos candidatos o atacante sorteia (por tipo de ataque) antes de escolher a brecha.
@export var amostras_alvo_ataque := 7
## Quanto o risco de cair no bloqueio pesa na nota do alvo (m equivalentes).
@export var peso_bloqueio_alvo := 2.5
## Distância (m) além da qual um defensor já não conta como cobrindo o alvo.
@export var distancia_cobertura_defensor := 4.0
## Aleatoriedade (m) somada à nota do alvo, para o ataque não ficar previsível.
@export var ruido_alvo_ataque := 0.7
## Espaço livre (nota do alvo, m) a partir do qual o atacante bate forte; abaixo, usa jogada de controle.
@export var espaco_livre_bater_forte := 1.6
## Peso extra de "explorar o bloqueio" quando o bloqueio fecha a linha do atacante.
@export var bonus_explorar_bloqueio_coberto := 0.6
## Atacante bate também levantamentos ruins: bola até X m além da linha de 3 m e até X m do ponto de ataque.
@export var folga_levantamento_ruim := 1.5
@export var distancia_max_atacante_levantamento := 4.5
## Saque mirando brechas: quantos alvos candidatos e quanto o melhor (mais longe dos recebedores) vale.
@export var amostras_alvo_saque := 6
@export_range(0.0, 1.0, 0.01) var chance_saque_na_brecha := 0.7

@export_group("Defesa e cobertura")
## Profundidade (m da rede) do defensor que cobre a largada atrás do bloqueio. 0 = ninguém cobre.
@export var z_cobertura_largada := 3.3
## Quanto esse defensor se desloca para o meio, na direção do bloqueio (0–1).
@export_range(0.0, 1.0, 0.01) var fracao_cobertura_largada := 0.6
## Quanto o defensor se desloca para a linha do ataque que leu no corpo do atacante (0–1).
@export_range(0.0, 1.0, 0.01) var peso_leitura_sinal := 0.7
## Profundidade (m da rede) onde o defensor procura a bola na linha lida (queda típica).
@export var profundidade_leitura_defesa := 5.5
## Só ajusta se o ponto lido estiver a menos disso (m) da posição-base do defensor.
@export var alcance_leitura_defesa := 3.0
## Janela (s antes da batida) em que o corpo do atacante adversário é lido (a passada).
@export var janela_sinal_passada := 0.9
## Fração do tempo de reação de quem cobre o ataque quando a bola volta do bloqueio.
@export_range(0.2, 1.0, 0.01) var fator_reacao_cobertura := 0.6

@export_group("Bloqueio")
@export var preferencia_bloqueio: PreferenciaBloqueio = PreferenciaBloqueio.MISTO
## Chance de bloqueio duplo no modo MISTO.
@export_range(0.0, 1.0, 0.01) var chance_bloqueio_duplo := 0.5
## Distância (m) entre os centros dos dois bloqueadores no bloqueio duplo (colados).
@export var separacao_bloqueio_duplo := 0.45
## O parceiro só entra no bloqueio duplo se chega na rede com esta folga (s) antes da batida
## (tempo de carregar e subir); senão o levantador bloqueia sozinho e o ponta defende.
@export var folga_bloqueio_duplo := 0.45
## Longe mais que isto (m) do lugar do bloqueio na hora de saltar: desiste e vai defender.
@export var distancia_max_salto_bloqueio := 1.0
## Enquanto o adversário monta a jogada, os pontas de um time que vai de bloqueio duplo esperam
## a esta distância (m) da rede (mais fundo não chegam a tempo para fechar o bloqueio).
@export var profundidade_espera_bloqueio_duplo := 2.2
## Mais longe que isto (m) do lugar do bloqueio, o bloqueador ainda corre (sem carregar o salto).
@export var distancia_colado_bloqueio := 0.4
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
## Chance de saque curto (logo depois da linha de 3 m) e faixa de profundidade (m da rede).
@export_range(0.0, 1.0, 0.01) var chance_saque_curto := 0.1
@export var saque_curto_z := Vector2(1.6, 3.2)
## Quanto atrás da linha de fundo (m) o sacador fica.
@export var recuo_saque_flutuante := 1.0
@export var recuo_saque_viagem := 3.0

@export_group("Execução")
## Técnica (0–1) que o jogo aplica no ConfigAtleta deste bot.
@export_range(0.0, 1.0, 0.01) var tecnica := 0.75
## Dispara a ação quando a bola for passar a menos desta fração do raio de contato.
@export_range(0.3, 1.0, 0.01) var fracao_raio_disparo := 0.95

## Levantar pulando (no ar): chance por levantamento, carga do pulo (0–1) e distância máxima da rede (m).
@export var chance_levantar_pulando := 0.0
@export var carga_salto_levante := 0.5
@export var distancia_max_levante_pulando := 3.5

@export_group("Levantador esperto e humores")
## Levantando no ar perto da rede: chance de, em vez de levantar, largar a bola de leve para o
## outro lado (cai rápido no chão). Sobe quando a frente adversária está vazia.
@export_range(0.0, 1.0, 0.01) var chance_largada_no_ar := 0.06
## Bola de segunda: distância (m) do defensor mais perto que já conta como "buraco" e o
## multiplicador máximo da chance quando o buraco é grande.
@export var vazio_segunda_m := 2.5
@export var fator_max_vazio_segunda := 2.5
## Profundidade (m da rede) da largada/segunda curta no campo adversário.
@export var largada_z := Vector2(0.9, 3.0)
## Humor AGRESSIVO: chance de atacar a segunda bola (cortada) em vez de largar.
@export_range(0.0, 1.0, 0.01) var chance_atacar_segunda := 0.0
## Peso do aproveitamento de cada atacante na distribuição (levantador INSEGURO usa mais).
@export var peso_eficiencia := 0.6
## Peixinho: bola até esta altura (m) ainda dá para mergulhar, e o líbero ganha este bônus no
## custo de ir na bola quando só chega mergulhando (ele "voa" mais que os outros).
@export var altura_max_peixinho := 0.75
@export var bonus_custo_peixinho := 0.2
## Mergulha em vez de correr para a manchete quando a sobra de tempo é menor que isto (s).
@export var folga_prefere_peixinho := 0.0
