## Decisões táticas dos bots (sem estado): alvos de ataque, de saque e de levantamento.
## Coordenadas "locais" = referencial do lado 1 (meu campo z>0, adversário z<0, minha esquerda x<0).
class_name TaticaBot
extends RefCounted

enum TipoAtaque { DIAGONAL, PARALELA, LARGADA, EXPLORAR_BLOQUEIO }

const GRAVIDADE := 9.81


## Sorteio ponderado. 'variedade' (0–1) aproxima os pesos da média (mais imprevisível).
static func sortear(pesos: PackedFloat32Array, variedade: float, rng: RandomNumberGenerator) -> int:
	var soma := 0.0
	var ativos := 0
	for w in pesos:
		if w > 0.0:
			soma += w
			ativos += 1
	if ativos == 0:
		return 0
	var media := soma / ativos
	var total := 0.0
	for w in pesos:
		if w > 0.0:
			total += lerpf(w, media, variedade)
	var r := rng.randf() * total
	for i in pesos.size():
		if pesos[i] <= 0.0:
			continue
		r -= lerpf(pesos[i], media, variedade)
		if r <= 0.0:
			return i
	return pesos.size() - 1


## Escolhe o tipo de ataque pelas tendências. 'linha_coberta' (0–1) = quanto o bloqueio
## adversário fecha a paralela; 'tem_bloqueio' libera a opção de explorar o bloqueio.
static func escolher_ataque(cfg: ConfigBot, rng: RandomNumberGenerator, linha_coberta: float,
		tem_bloqueio: bool, bonus_explorar := 0.0) -> TipoAtaque:
	var pesos := PackedFloat32Array([
		cfg.peso_diagonal,
		cfg.peso_paralela * (1.0 - cfg.leitura_bloqueio * linha_coberta),
		cfg.peso_largada * (1.0 + cfg.leitura_bloqueio * (1.0 if tem_bloqueio else -0.5)),
		(cfg.peso_explorar_bloqueio * (1.0 + bonus_explorar * linha_coberta * 3.0)) if tem_bloqueio else 0.0,
	])
	return sortear(pesos, cfg.variedade_jogadas, rng) as TipoAtaque


## Alvo (local, no chão) para um tipo de ataque saindo do ponto de ataque local 'pa'.
static func alvo_ataque(tipo: TipoAtaque, pa: Vector3, cfg: ConfigBot, quadra: ConfigQuadra,
		rng: RandomNumberGenerator) -> Vector3:
	var hw := quadra.meia_largura()
	var fundo := quadra.meio_comprimento()
	var m := cfg.margem_linhas_ataque
	var s := signf(pa.x) if absf(pa.x) > 0.8 else (1.0 if rng.randf() < 0.5 else -1.0)
	match tipo:
		TipoAtaque.PARALELA:
			return Vector3(s * (hw - m - rng.randf() * 0.6), 0, -rng.randf_range(5.0, fundo - m))
		TipoAtaque.LARGADA:
			return Vector3(clampf(pa.x * 0.7 + rng.randf_range(-0.8, 0.8), -hw + m, hw - m), 0,
				-rng.randf_range(1.2, 2.5))
		TipoAtaque.EXPLORAR_BLOQUEIO:
			return Vector3(s * (hw + rng.randf_range(1.0, 2.0)), 0, -rng.randf_range(1.0, 2.5))
	return Vector3(-s * rng.randf_range(1.5, hw - m), 0, -rng.randf_range(4.5, fundo - m))


## Direção-isca do corpo para disfarçar um ataque (a opção "oposta").
static func tipo_isca(tipo: TipoAtaque) -> TipoAtaque:
	return TipoAtaque.PARALELA if tipo == TipoAtaque.DIAGONAL else TipoAtaque.DIAGONAL


## Alvo (local) do saque conforme a agressividade.
static func alvo_saque(cfg: ConfigBot, quadra: ConfigQuadra, rng: RandomNumberGenerator) -> Vector3:
	var hw := quadra.meia_largura()
	var fundo := quadra.meio_comprimento()
	var m := lerpf(cfg.margem_saque, 0.4, cfg.agressividade_saque)
	if rng.randf() < cfg.chance_saque_curto:
		# Saque curto: cai logo depois da linha de 3 m, longe dos passadores do fundo.
		return Vector3(rng.randf_range(-hw + m, hw - m), 0, -rng.randf_range(cfg.saque_curto_z.x, cfg.saque_curto_z.y))
	var z_min := lerpf(3.0, 5.5, cfg.agressividade_saque * rng.randf())
	return Vector3(rng.randf_range(-hw + m, hw - m), 0, -rng.randf_range(z_min, fundo - m))


## Ponto no chão para mandar um levantamento (ápice 'apice') que desce passando pela
## altura 'h_ataque' no ponto de ataque 'pa' (mundo). Conta sem ar; o atacante se ajusta.
static func alvo_levantamento(origem: Vector3, pa: Vector3, h_ataque: float, apice: float,
		raio: float) -> Vector3:
	var y := maxf(apice, origem.y + 0.8)
	var t_sobe := sqrt(2.0 * maxf(y - origem.y, 0.01) / GRAVIDADE)
	var t_ate_ataque := sqrt(2.0 * maxf(y - h_ataque, 0.01) / GRAVIDADE)
	var t_ate_chao := sqrt(2.0 * maxf(y - raio, 0.01) / GRAVIDADE)
	var fracao := (t_sobe + t_ate_ataque) / (t_sobe + t_ate_chao)
	var d := Vector3(pa.x - origem.x, 0, pa.z - origem.z) / maxf(fracao, 0.3)
	return Vector3(origem.x + d.x, raio, origem.z + d.z)
