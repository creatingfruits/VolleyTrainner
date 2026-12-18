## Mede onde o saque cai em relação ao alvo (30 saques por tipo, contato perfeito).
## Uso: godot --headless --path . -s res://tools/medir_precisao_saque.gd
extends SceneTree

const N := 30

func _init() -> void:
	var cb: ConfigBola = load("res://data/bola_oficial.tres")
	var cq: ConfigQuadra = load("res://data/quadra_oficial.tres")
	var cc: ConfigContato = load("res://data/contato_padrao.tres")
	var a := Atleta.new()
	var cfg := ConfigAtleta.new()
	cfg.tecnica = 1.0
	a.config = cfg
	a.lado = 1
	a._ready()
	var c := Contato.new(cc, cb, cq, 5)
	var res := Contato.Resultado.new()
	var fis := FisicaBola.new(cb, cq)
	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	for tipo in TipoSaque.quantidade():
		var z := Contato.zona_ideal(tipo)
		var soma := 0.0
		var pior := 0.0
		var rede := 0
		var vel := 0.0
		var t0 := Time.get_ticks_usec()
		for i in N:
			a.teleportar(Vector3(rng.randf_range(-3, 3), 0, cq.meio_comprimento() + 1.0))
			var alvo := Vector3(rng.randf_range(-3.5, 3.5), 0, -rng.randf_range(6.5, 7.8))
			c.saque_humano(a, fis, tipo, alvo, rng.randf_range(z.x, z.y), res)
			vel += res.velocidade.length() / N
			var q: Dictionary = fis.prever_queda()
			var p: Vector3 = q["ponto"]
			var d := Vector2(p.x - alvo.x, p.z - alvo.z).length()
			soma += d / N
			pior = maxf(pior, d)
			if q["tocou_rede"] or not q["cruzou_rede"]:
				rede += 1
		print("%s: erro medio %.2f m, pior %.2f m, rede/fora %d, vel %.1f m/s, %.1f ms/saque" % [Contato.nome(tipo), soma, pior, rede, vel, (Time.get_ticks_usec() - t0) / 1000.0 / N])
	quit()
