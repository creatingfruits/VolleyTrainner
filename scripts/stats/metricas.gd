## Contas usadas pelas estatísticas (funções puras, fáceis de testar).
class_name Metricas
extends RefCounted


## Divisão que devolve 0 quando não há tentativas.
static func razao(parte: float, total: float) -> float:
	return parte / total if total > 0.0 else 0.0


## Eficiência no estilo do vôlei: (acertos − erros) / tentativas.
static func eficiencia(acertos: int, erros: int, tentativas: int) -> float:
	return razao(acertos - erros, tentativas)


static func media(valores: Array) -> float:
	if valores.is_empty():
		return 0.0
	var soma := 0.0
	for v in valores:
		soma += float(v)
	return soma / valores.size()


## Desvio padrão populacional (quanto os valores variam em volta da média).
static func desvio(valores: Array) -> float:
	if valores.size() < 2:
		return 0.0
	var m := media(valores)
	var soma := 0.0
	for v in valores:
		soma += pow(float(v) - m, 2.0)
	return sqrt(soma / valores.size())


## Número com vírgula decimal (padrão brasileiro): 1.4 -> "1,4".
static func formatar(valor: float, casas := 1) -> String:
	return String.num(valor, casas).replace(".", ",") if casas > 0 else str(roundi(valor))


static func porcentagem(fracao: float) -> String:
	return "%d%%" % roundi(fracao * 100.0)


## Soma dois dicionários de contadores: números somam, listas juntam, dicionários recursivos.
static func somar_em(destino: Dictionary, origem: Dictionary) -> void:
	for chave in origem:
		var v: Variant = origem[chave]
		if v is Dictionary:
			if not destino.has(chave):
				destino[chave] = {}
			somar_em(destino[chave], v)
		elif v is Array:
			if not destino.has(chave):
				destino[chave] = []
			destino[chave].append_array(v)
		elif v is int or v is float:
			destino[chave] = destino.get(chave, 0) + v
