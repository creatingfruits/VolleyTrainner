## Mede para onde vai a manchete de defesa de uma cortada forte (distância do alvo e da quadra).
## Uso: godot --headless --path . -s res://tools/medir_defesa.gd
extends SceneTree


func _initialize() -> void:
	var cb: ConfigBola = load("res://data/bola_oficial.tres")
	var cq: ConfigQuadra = load("res://data/quadra_oficial.tres")
	var cc: ConfigContato = load("res://data/contato_padrao.tres")
	var contato := Contato.new(cc, cb, cq, 3)
	var fis := FisicaBola.new(cb, cq)
	for kmh in [50.0, 70.0, 90.0]:
		for q_alvo in [1.0, 0.7, 0.4]:
			var erros := []
			var fora := 0
			for i in 40:
				var a := Atleta.new()
				a.config = load("res://data/atleta_jogador.tres")
				a.lado = 1
				a._ready()
				a.teleportar(Vector3(1.0, 0.0, 6.0))
				a.yaw = 0.0
				a.iniciar_acao(Atleta.Acao.MANCHETE)
				var pc := a.ponto_contato(Atleta.Acao.MANCHETE)
				var r := a.raio_contato(Atleta.Acao.MANCHETE)
				# Desvio do centro para dar a qualidade pedida (q = 1 - (d/r)^2, ajustado pela técnica).
				var d := r * sqrt(clampf(1.0 - q_alvo, 0.0, 0.99))
				var bpos := pc + Vector3(d, 0, 0)
				fis.lancar(bpos, Vector3(0, -3.0, kmh / 3.6))
				var alvo := Vector3(0.5, 0, 1.0)  # o levantador perto da rede
				var res := Contato.Resultado.new()
				contato.tentar(a, fis, alvo, res)
				fis.lancar(fis.posicao, res.velocidade, res.giro)
				var p: Vector3 = fis.prever_queda()["ponto"]
				erros.append(Vector2(p.x - alvo.x, p.z - alvo.z).length())
				if absf(p.x) > cq.meia_largura() or p.z < 0.0 or p.z > cq.meio_comprimento():
					fora += 1
				a.free()
			erros.sort()
			print("%3.0f km/h q=%.1f  erro mediano %.1f m  pior %.1f m  fora/do outro lado %d/40" % [kmh, q_alvo, erros[20], erros[39], fora])
	quit(0)
