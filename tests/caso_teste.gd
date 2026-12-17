## Base dos testes automáticos. Cada arquivo tests/test_*.gd herda daqui
## e cada função que começa com "test_" vira um teste.
## (Executor próprio e pequeno, para não depender de plugin externo.)
class_name CasoTeste
extends RefCounted

var falhas: PackedStringArray = []


func verificar(condicao: bool, mensagem: String) -> void:
	if not condicao:
		falhas.append(mensagem)


func verificar_igual(obtido: Variant, esperado: Variant, mensagem: String) -> void:
	if obtido != esperado:
		falhas.append("%s (obtido %s, esperado %s)" % [mensagem, obtido, esperado])


func verificar_perto(obtido: float, esperado: float, tolerancia: float, mensagem: String) -> void:
	if absf(obtido - esperado) > tolerancia:
		falhas.append("%s (obtido %.4f, esperado %.4f ± %.4f)" % [mensagem, obtido, esperado, tolerancia])
