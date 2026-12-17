## Posições-base do 4x4 (1 levantador fixo na rede + pontas esquerda/direita + líbero no meio).
## Todas as posições são do LADO 1 (z>0, time virado para -Z: a esquerda do time é x<0).
## Para o lado -1 use posicao(), que espelha x e z.
## Cada lista tem 4 posições na ordem do enum ContextoJogo.Papel:
## [LEVANTADOR, PONTA_ESQUERDA, PONTA_DIREITA, LIBERO].
class_name Formacao4x4
extends Resource

@export_group("Saque")
## Time recebendo o saque.
@export var recepcao: Array[Vector3] = [
	Vector3(1.5, 0, 1.0), Vector3(-2.8, 0, 6.0), Vector3(2.8, 0, 6.0), Vector3(0.0, 0, 6.8)]
## Time sacando (quem não saca).
@export var saque_proprio: Array[Vector3] = [
	Vector3(0.5, 0, 0.9), Vector3(-3.0, 0, 5.5), Vector3(3.0, 0, 5.5), Vector3(0.0, 0, 7.0)]
## Ordem de quem saca (papéis), repetida durante o set.
@export var ordem_saque: Array[int] = [2, 3, 1, 0]
## Posição lateral (x) do sacador; a profundidade vem do ConfigBot (recuo).
@export var x_saque := 2.0

@export_group("Defesa")
## Ataque adversário vindo da minha esquerda (x<0), do meio e da minha direita (x>0).
## O levantador (e o ponta do bloqueio duplo) vão para o bloqueio; estas são as posições sem bloqueio.
@export var defesa_esquerda: Array[Vector3] = [
	Vector3(-2.5, 0, 0.6), Vector3(-3.7, 0, 5.0), Vector3(2.8, 0, 4.8), Vector3(0.6, 0, 7.4)]
@export var defesa_meio: Array[Vector3] = [
	Vector3(0.0, 0, 0.6), Vector3(-3.0, 0, 5.2), Vector3(3.0, 0, 5.2), Vector3(0.0, 0, 7.4)]
@export var defesa_direita: Array[Vector3] = [
	Vector3(2.5, 0, 0.6), Vector3(-2.8, 0, 4.8), Vector3(3.7, 0, 5.0), Vector3(-0.6, 0, 7.4)]

@export_group("Ataque")
## Depois do primeiro toque: atacantes vão para o início da passada (≈ comprimento_passada atrás
## da decolagem); levantador vai para a zona.
@export var transicao: Array[Vector3] = [
	Vector3(1.0, 0, 1.1), Vector3(-4.0, 0, 2.9), Vector3(3.9, 0, 2.9), Vector3(0.0, 0, 6.2)]
## Onde cada papel bate na bola (x, z; y ignorado). Líbero = bola de fundo (atrás da linha de 3 m).
@export var pontos_ataque: Array[Vector3] = [
	Vector3(0.5, 0, 0.8), Vector3(-3.5, 0, 0.9), Vector3(3.5, 0, 0.9), Vector3(0.0, 0, 3.6)]
## Zona de levantamento (alvo da recepção/defesa).
@export var zona_levantador := Vector3(1.0, 0, 1.2)
## Cobertura do ataque: deslocamentos em relação ao ponto de ataque, para ataque pela ESQUERDA
## (x é espelhado se o ataque for pela direita). Ordem: levantador, depois os outros dois.
@export var cobertura: Array[Vector3] = [
	Vector3(1.3, 0, 0.7), Vector3(-0.2, 0, 2.0), Vector3(1.9, 0, 2.3), Vector3(0.6, 0, 4.0)]


## Posição de um papel numa lista, já no lado certo (espelha x e z para o lado -1).
func posicao(lista: Array[Vector3], papel: int, lado: int) -> Vector3:
	return espelhar(lista[papel], lado)


static func espelhar(p: Vector3, lado: int) -> Vector3:
	return Vector3(p.x * lado, p.y, p.z * lado)


## Papel que saca no saque número 'indice' (0, 1, 2…) do time.
func papel_sacador(indice: int) -> int:
	return ordem_saque[indice % ordem_saque.size()]


## Defesa conforme a posição x (no referencial do lado 1) do ataque adversário.
func defesa_para(x_local: float) -> Array[Vector3]:
	if x_local < -1.5:
		return defesa_esquerda
	if x_local > 1.5:
		return defesa_direita
	return defesa_meio
