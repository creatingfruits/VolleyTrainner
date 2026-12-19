## Estado compartilhado da partida, lido pelos cérebros dos bots e pelo controle
## do jogador. Quem escreve é o modo de jogo (Modo4x4); os bots só leem
## (exceto 'chamada', que o atleta que vai na bola preenche).
class_name ContextoJogo
extends RefCounted

enum Papel { LEVANTADOR, PONTA_ESQUERDA, PONTA_DIREITA, LIBERO }
enum Fase {
	PREPARANDO_SAQUE,  ## bola morta, atletas indo para as posições de saque/recepção
	SAQUE,             ## sacador com a bola (lançando/batendo)
	BOLA_EM_JOGO,      ## rally
	PONTO,             ## ponto marcado, pausa antes do próximo saque
}

var quadra: ConfigQuadra
var regras: ConfigRegras
var fisica: FisicaBola
var fase: Fase = Fase.PREPARANDO_SAQUE
## Todos os atletas em quadra (os dois times).
var atletas: Array[Atleta] = []
## id_jogador -> Papel
var papeis := {}
## Lado que sacou o rally atual e o atleta sacador.
var lado_sacador := 1
var sacador: Atleta
## Lado que está com a bola agora (último a tocar ou o campo onde ela está) e toques desse lado.
var lado_posse := 1
var toques_lado := 0
## Último atleta que tocou na bola (null no começo do rally).
var ultimo_toque: Atleta
var tipo_ultimo_toque: Atleta.Acao = Atleta.Acao.NENHUMA
## Qualidade do último contato (0–1) — o levantador usa a do passe (A/B/C).
var qualidade_ultimo_toque := 0.0
## Previsão de onde/quando a bola cai (atualizada pelo modo a cada contato).
var previsao_ponto := Vector3.ZERO
var previsao_tempo := 0.0
## Atleta que "chamou" a bola ("minha!"). Os outros do time saem da frente.
var chamada: Atleta
## O jogador humano já apertou uma ação (armada ou em curso)? Os bots usam para socorrer.
var humano_armado := false
## Tempo do jogo (s), para tempos de reação.
var tempo := 0.0
## Atacante que pediu o levantamento ("BOLA!"): o levantador do time prioriza quem pediu.
## Vale até o levantamento do time (o modo limpa) ou por 'duracao_pedido' s.
var pedido_bola: Atleta
var t_pedido := -100.0
## Levantamentos recentes de cada time por papel (lado -> {papel: peso que decai}),
## para o levantador distribuir o jogo e não esquecer nenhum atacante.
var distribuicao := {1: {}, -1: {}}


## Quem do time 'lado' pediu a bola há menos de 'duracao' s (null se ninguém).
## Configuração de bot de cada atleta (o humor muda a de cada um): Atleta -> ConfigBot.
var configs_bot := {}
## Aproveitamento no ataque de cada atleta nesta partida: Atleta -> [tentativas, pontos, erros].
var aproveitamento := {}


func registrar_ataque(a: Atleta) -> void:
	var r: Array = aproveitamento.get(a, [0, 0, 0])
	r[0] += 1
	aproveitamento[a] = r


func registrar_resultado_ataque(a: Atleta, ponto: bool) -> void:
	var r: Array = aproveitamento.get(a, [0, 0, 0])
	r[1 if ponto else 2] += 1
	aproveitamento[a] = r


## Nota do atacante (0–1): pontos menos erros sobre as tentativas (começa em 0,5).
func eficiencia(a: Atleta) -> float:
	var r: Array = aproveitamento.get(a, [0, 0, 0])
	return clampf((float(r[1] - r[2]) + 1.0) / (float(r[0]) + 2.0) * 0.5 + 0.5, 0.0, 1.0)


func pedido_valido(lado: int, duracao: float) -> Atleta:
	if pedido_bola == null or pedido_bola.lado != lado or tempo - t_pedido > duracao:
		return null
	return pedido_bola


func pedir_bola(a: Atleta) -> void:
	pedido_bola = a
	t_pedido = tempo


## Registra um levantamento do time para 'papel' (os anteriores pesam cada vez menos).
func registrar_distribuicao(lado: int, papel_alvo: int, decaimento: float) -> void:
	var d: Dictionary = distribuicao[lado]
	for k in d:
		d[k] = d[k] * decaimento
	d[papel_alvo] = float(d.get(papel_alvo, 0.0)) + 1.0


## Peso recente de levantamentos para 'papel' no time 'lado'.
func levantamentos_recentes(lado: int, papel_alvo: int) -> float:
	return float(distribuicao[lado].get(papel_alvo, 0.0))


func atletas_do_lado(lado: int) -> Array[Atleta]:
	var r: Array[Atleta] = []
	for a in atletas:
		if a.lado == lado:
			r.append(a)
	return r


func papel(a: Atleta) -> Papel:
	return papeis.get(a.id_jogador, Papel.LIBERO)


func atleta_com_papel(lado: int, p: Papel) -> Atleta:
	for a in atletas:
		if a.lado == lado and papel(a) == p:
			return a
	return null


## Lado da quadra em que um ponto (mundo) está: 1 (z>0) ou -1.
static func lado_do_ponto(p: Vector3) -> int:
	return 1 if p.z >= 0.0 else -1


## Toques que o time `lado` já deu nesta posse. 0 se a bola veio do outro time (ex.: logo
## depois do ataque deles, toques_lado ainda conta os toques de lá até alguém daqui tocar).
func toques_de(lado: int) -> int:
	if ultimo_toque == null or ultimo_toque.lado != lado:
		return 0
	return toques_lado
