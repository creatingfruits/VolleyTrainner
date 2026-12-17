## Estados de pose/animação de um atleta. Compartilhado entre a lógica
## (Atleta, cérebro dos bots, controle do jogador) e o visual (CorpoAtleta, MaosPrimeiraPessoa).
class_name Pose
extends RefCounted

enum Estado {
	PRONTO,            ## base de expectativa: joelhos flexionados, mãos à frente
	CORRENDO,          ## corrida (usa a velocidade para o ciclo de passos)
	DESLOCAMENTO,      ## passo lateral/curto (shuffle), corpo de frente para a bola
	PASSADA,           ## passada de ataque (2–3 passos, braços vão para trás)
	CARREGANDO_SALTO,  ## agachado juntando força (progresso 0–1 = carga)
	SALTO_ATAQUE,      ## no ar, braço de ataque armado atrás da cabeça
	BATIDA,            ## braço descendo na bola (progresso 0–1)
	SALTO_BLOQUEIO,    ## salto com as duas mãos acima da rede
	MANCHETE,          ## antebraços juntos formando a plataforma
	TOQUE,             ## mãos acima da testa formando o "triângulo"
	SAQUE_LANCAMENTO,  ## lança a bola para cima com a mão não dominante
	SAQUE_BATIDA,      ## batida do saque (por cima)
	SAQUE_POR_BAIXO,   ## saque por baixo
	PEIXINHO,          ## mergulho/peixinho (progresso 0–1: voo e chegada ao chão)
	CAIDO,             ## no chão depois do peixinho, levantando
	COMEMORAR,         ## comemoração de ponto
	LAMENTAR,          ## lamento (ponto perdido): cabeça baixa, ombros caídos
}

## Dados de uma pose. Reaproveitado a cada quadro (sem alocar).
var estado: Estado = Estado.PRONTO
## 0–1 dentro do estado (carga do salto, fase da batida, fase do peixinho…).
var progresso := 0.0
## Velocidade do corpo no espaço do mundo (m/s), para o ciclo de passos e inclinação.
var velocidade := Vector3.ZERO
## Ponto do mundo para onde o atleta olha (normalmente a bola).
var olhar_para := Vector3.ZERO
## Ponto do mundo onde as mãos devem encontrar a bola (contato); ignorado se usar_alvo_maos=false.
var alvo_maos := Vector3.ZERO
var usar_alvo_maos := false
## Mão dominante: true = destro.
var destro := true
