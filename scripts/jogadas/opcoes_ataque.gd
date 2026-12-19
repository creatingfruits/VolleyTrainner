## Escolhas de quem ataca (jogador humano e bots usam o mesmo contrato): força da batida,
## tipo de golpe, finta (toque suave por cima do bloqueio) e efeito (giro) na bola.
## O Modo4x4 entrega isto ao Contato antes de cada ataque (Contato.opcoes_ataque).
class_name OpcoesAtaque
extends RefCounted

## RETO = giro normal para frente; ESQUERDA/DIREITA = a bola curva para o lado (vista de quem
## ataca) e fecha no alvo; BAIXO = muito giro para frente: sobe e mergulha logo depois do bloqueio.
enum Efeito { RETO, ESQUERDA, DIREITA, BAIXO }

## Tipo de golpe (o que o atacante faz com a mão):
##   CORTADA  = bola forte e reta no ponto mirado (diagonal, paralela, meio — a mira decide);
##   EXPLORAR = bate de propósito na mão de fora do bloqueio para a bola espirrar para fora;
##   CORTE    = golpe de punho em ângulo fechado: cai curto, perto da rede e da lateral;
##   MEIA     = bola de meia força com muito giro (roll shot): passa o bloqueio e mergulha no fundo.
enum Golpe { CORTADA, EXPLORAR, CORTE, MEIA }

## Níveis de força (fração da velocidade máxima da cortada) e nomes para a tela.
const FORCAS: Array[float] = [0.6, 0.8, 1.0]
const NOMES_FORCA: Array[String] = ["SUAVE", "MÉDIA", "FORTE"]
const NOMES_EFEITO: Array[String] = ["RETO", "ESQ", "DIR", "BAIXO"]
const NOMES_GOLPE: Array[String] = ["CORTADA", "EXPLORAR", "CORTE", "MEIA"]

## Fração da velocidade máxima (0,5–1). Mais forte = mais rápida e mais difícil de defender,
## mas com mais erro de mira; mais suave = mais precisa.
var forca := 1.0
## Finta: em vez de cortar, um toque macio por cima do bloqueio (cai curto no alvo).
var finta := false
var efeito: Efeito = Efeito.RETO
var golpe: Golpe = Golpe.CORTADA
## EXPLORAR: ponto (mundo) da mão do bloqueio por onde a bola deve passar. INF = sem bloqueio
## (aí o golpe vira uma paralela forte perto da linha).
var passagem := Vector3.INF
## Ápice (m) do levantamento de toque (bots criativos: rápida/média/alta). < 0 = padrão do ConfigContato.
var apice := -1.0


static func com(f := 1.0, fi := false, e: Efeito = Efeito.RETO, g: Golpe = Golpe.CORTADA) -> OpcoesAtaque:
	var o := OpcoesAtaque.new()
	o.forca = clampf(f, 0.5, 1.0)
	o.finta = fi
	o.efeito = e
	o.golpe = g
	return o
