## Mede o custo (ms) de cada etapa do saque do jogador. Uso: godot --headless -s res://tools/medir_saque.gd
extends SceneTree

func _init() -> void:
	var cb: ConfigBola = load("res://data/bola_oficial.tres")
	var cq: ConfigQuadra = load("res://data/quadra_oficial.tres")
	var cc: ConfigContato = load("res://data/contato_padrao.tres")
	var a := Atleta.new()
	a.config = ConfigAtleta.new()
	a.lado = 1
	a._ready()
	a.teleportar(Vector3(0, 0, cq.meio_comprimento() + 1.0))
	var c := Contato.new(cc, cb, cq, 3)
	var res := Contato.Resultado.new()
	var fis := FisicaBola.new(cb, cq)
	for tipo in TipoSaque.quantidade():
		var z := Contato.zona_ideal(tipo)
		var origem := Contato.ponto_contato_saque(tipo, a)
		var t0 := Time.get_ticks_usec()
		var n := 0
		var pior := 0.0
		for i in 12:
			var alvo := Vector3(-3.0 + i * 0.5, 0, -2.5 - i * 0.5)
			var f := lerpf(0.1, 1.0, i / 11.0)
			var s := Time.get_ticks_usec()
			Contato.prever_trajetoria(cb, cq, origem, alvo, tipo, f)
			pior = maxf(pior, (Time.get_ticks_usec() - s) / 1000.0)
			n += 1
		var prev := (Time.get_ticks_usec() - t0) / 1000.0 / n
		t0 = Time.get_ticks_usec()
		c.iniciar_saque_humano(a, fis, tipo)
		var lanc := (Time.get_ticks_usec() - t0) / 1000.0
		t0 = Time.get_ticks_usec()
		c.atraso_salto(tipo, a)
		c.inicio_carga_salto(tipo, a)
		var salto := (Time.get_ticks_usec() - t0) / 1000.0
		t0 = Time.get_ticks_usec()
		for i in 5:
			c.saque_humano(a, fis, tipo, Vector3(1, 0, -6), (z.x + z.y) * 0.5, res)
		var bat := (Time.get_ticks_usec() - t0) / 1000.0 / 5.0
		print("%s: previa media %.1f ms (pior %.1f) | lancar %.1f | salto %.1f | bater %.1f" % [Contato.nome(tipo), prev, pior, lanc, salto, bat])
	quit()
