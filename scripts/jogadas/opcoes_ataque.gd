## Escolhas de quem ataca (jogador humano e bots usam o mesmo contrato): força da batida,
## finta (toque suave por cima do bloqueio) e efeito (giro) na bola.
## O Modo4x4 entrega isto ao Contato antes de cada ataque (Contato.opcoes_ataque).
class_name OpcoesAtaque
extends RefCounted

## RETO = giro normal para frente; ESQUERDA/DIREITA = a bola curva para o lado (vista de quem
## ataca) e fecha no alvo; BAIXO = muito giro para frente: sobe e mergulha logo depois do bloqueio.
enum Efeito { RETO, ESQUERDA, DIREITA, BAIXO }

## Níveis de força (fração da velocidade máxima da cortada) e nomes para a tela.
const FORCAS: Array[float] = [0.6, 0.8, 1.0]
const NOMES_FORCA: Array[String] = ["SUAVE", "MÉDIA", "FORTE"]
const NOMES_EFEITO: Array[String] = ["RETO", "ESQ", "DIR", "BAIXO"]

## Fração da velocidade máxima (0,5–1). Mais forte = mais rápida e mais difícil de defender,
## mas com mais erro de mira; mais suave = mais precisa.
var forca := 1.0
## Finta: em vez de cortar, um toque macio por cima do bloqueio (cai curto no alvo).
var finta := false
var efeito: Efeito = Efeito.RETO
## Ápice (m) do levantamento de toque (bots criativos: rápida/média/alta). < 0 = padrão do ConfigContato.
var apice := -1.0


static func com(f := 1.0, fi := false, e: Efeito = Efeito.RETO) -> OpcoesAtaque:
	var o := OpcoesAtaque.new()
	o.forca = clampf(f, 0.5, 1.0)
	o.finta = fi
	o.efeito = e
	return o
