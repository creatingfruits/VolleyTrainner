## Perfil de um atleta: atributos (altura, força, pulo, velocidade, fôlego) e humor (o jeito de
## jogar). Bots recebem um perfil sorteado por papel; o jogador define o seu nas configurações.
## O perfil muda o ConfigAtleta (corpo) e, para bots, o ConfigBot (decisões), e tem cor/visual
## próprio para cada humor e cada atributo.
class_name PerfilAtleta
extends RefCounted

## Atributos de 0 (fraco) a 1 (excelente). A altura é em metros.
var altura_m := 1.85
var forca := 0.5
var pulo := 0.5
var velocidade := 0.5
var folego := 0.5
## Chave do humor (HUMORES). "" = jogador humano (sem humor de bot).
var humor := &"PADRAO"

## Nome, cor, símbolo e descrição curta de cada humor, e para quais papéis ele é sorteado.
## Papéis: 0 levantador, 1 e 2 pontas, 3 líbero (ContextoJogo.Papel).
const HUMORES := {
	&"PADRAO": {"nome": "PADRÃO", "cor": Color("b8c4d9"), "simbolo": "=", "papeis": [0, 1, 2, 3],
		"descricao": "Joga o normal: distribui bem e não inventa."},
	&"AGRESSIVO": {"nome": "AGRESSIVO", "cor": Color("ff5a4a"), "simbolo": "!", "papeis": [0],
		"descricao": "Passa de segunda e ataca a segunda bola nos buracos."},
	&"INSEGURO": {"nome": "INSEGURO", "cor": Color("b9a6ff"), "simbolo": "?", "papeis": [0],
		"descricao": "Levanta mais para quem acerta mais; bolas altas e seguras."},
	&"TATICO": {"nome": "TÁTICO", "cor": Color("4fd6c8"), "simbolo": "#", "papeis": [0],
		"descricao": "Inventa jogadas o tempo todo: meio, tempo, isca e combinações."},
	&"VELOZ": {"nome": "VELOZ", "cor": Color("ffd23f"), "simbolo": ">", "papeis": [0],
		"descricao": "Bolas rápidas e baixas, levanta pulando."},
	&"CONSERVADOR": {"nome": "CONSERVADOR", "cor": Color("7fb069"), "simbolo": "o", "papeis": [0],
		"descricao": "Bola alta na ponta, quase sem risco."},
	&"CANHAO": {"nome": "CANHÃO", "cor": Color("ff8c2e"), "simbolo": "*", "papeis": [1, 2],
		"descricao": "Bate sempre forte, quase nunca larga."},
	&"MALANDRO": {"nome": "MALANDRO", "cor": Color("e070ff"), "simbolo": "~", "papeis": [1, 2],
		"descricao": "Larga, explora o bloqueio e disfarça para onde vai bater."},
	&"FRIO": {"nome": "FRIO", "cor": Color("6fb7ff"), "simbolo": "-", "papeis": [1, 2],
		"descricao": "Erra pouco: força média e longe das linhas."},
	&"VOADOR": {"nome": "VOADOR", "cor": Color("5ce07a"), "simbolo": "^", "papeis": [3],
		"descricao": "Mergulha em tudo: peixinho nas bolas longe."},
	&"LEITOR": {"nome": "LEITOR", "cor": Color("f2f2f2"), "simbolo": "@", "papeis": [3],
		"descricao": "Lê o atacante cedo e já está no lugar."},
}
## Nome e cor de cada atributo (para as barras das telas e o visual do corpo).
const ATRIBUTOS := ["forca", "pulo", "velocidade", "folego"]
const NOMES_ATRIBUTO := {"altura": "ALTURA", "forca": "FORÇA", "pulo": "PULO", "velocidade": "VELOCIDADE",
	"folego": "FÔLEGO"}
const CORES_ATRIBUTO := {"altura": Color("d9b45a"), "forca": Color("ff6b4a"), "pulo": Color("5ce07a"),
	"velocidade": Color("ffd23f"), "folego": Color("6fb7ff")}
## Tênis: devagar (cinza) -> rápido (amarelo neon). Meias: pulo baixo (branca) -> alto (verde).
const COR_TENIS_LENTO := Color("3a3f4f")
const COR_TENIS_RAPIDO := Color("ffd23f")
const COR_MEIA_BAIXO := Color("e8ebf2")
const COR_MEIA_ALTO := Color("5ce07a")


static func nome_humor(h: StringName) -> String:
	return HUMORES[h]["nome"] if HUMORES.has(h) else "VOCÊ"


static func cor_humor(h: StringName) -> Color:
	return HUMORES[h]["cor"] if HUMORES.has(h) else Color("d9b45a")


static func descricao_humor(h: StringName) -> String:
	return HUMORES[h]["descricao"] if HUMORES.has(h) else "Você controla este atleta."


## Humores possíveis para um papel.
static func humores_do_papel(papel: int) -> Array[StringName]:
	var r: Array[StringName] = []
	for k in HUMORES:
		if papel in HUMORES[k]["papeis"]:
			r.append(k)
	return r


## Perfil aleatório (e reprodutível pela semente) para um bot.
static func sortear(papel: int, cfg: ConfigPerfis, semente: int) -> PerfilAtleta:
	var rng := RandomNumberGenerator.new()
	rng.seed = semente
	var p := PerfilAtleta.new()
	var faixa := cfg.altura_ponta
	match papel:
		ContextoJogo.Papel.LEVANTADOR: faixa = cfg.altura_levantador
		ContextoJogo.Papel.LIBERO: faixa = cfg.altura_libero
	p.altura_m = snappedf(rng.randf_range(faixa.x, faixa.y), 0.01)
	p.forca = rng.randf_range(cfg.faixa_sorteio.x, cfg.faixa_sorteio.y)
	p.pulo = rng.randf_range(cfg.faixa_sorteio.x, cfg.faixa_sorteio.y)
	p.velocidade = rng.randf_range(cfg.faixa_sorteio.x, cfg.faixa_sorteio.y)
	p.folego = rng.randf_range(cfg.faixa_sorteio.x, cfg.faixa_sorteio.y)
	var opcoes := humores_do_papel(papel)
	p.humor = opcoes[rng.randi() % opcoes.size()]
	return p


## Perfil do jogador a partir das configurações salvas (Sessao).
static func do_jogador() -> PerfilAtleta:
	var p := PerfilAtleta.new()
	p.altura_m = Sessao.atleta_altura
	p.forca = Sessao.atleta_forca
	p.pulo = Sessao.atleta_pulo
	p.velocidade = Sessao.atleta_velocidade
	p.folego = Sessao.atleta_folego
	p.humor = &""
	return p


## Média dos atributos (0–1), para ordenar e para a nota geral das telas.
func geral() -> float:
	return (forca + pulo + velocidade + folego) / 4.0


## Aplica os atributos no corpo. Bots: impulsão pela faixa do papel; jogador: multiplica a
## impulsão própria dele (calibrada para a 1ª pessoa).
func aplicar(c: ConfigAtleta, cfg: ConfigPerfis, humano: bool, papel := -1) -> void:
	c.altura = altura_m
	if humano:
		c.impulsao *= lerpf(cfg.fator_impulsao_jogador.x, cfg.fator_impulsao_jogador.y, pulo)
	else:
		var f := cfg.impulsao_bot
		if papel == ContextoJogo.Papel.LIBERO or papel == ContextoJogo.Papel.LEVANTADOR:
			f = cfg.impulsao_bot_libero
		c.impulsao = lerpf(f.x, f.y, pulo)
	var fv := lerpf(cfg.fator_velocidade.x, cfg.fator_velocidade.y, velocidade)
	c.vel_max_frente *= fv
	c.vel_max_lateral *= fv
	c.vel_max_tras *= fv
	c.aceleracao *= fv
	var ff := lerpf(cfg.fator_forca.x, cfg.fator_forca.y, forca)
	c.ataque_kmh_max *= ff
	c.saque_kmh_max *= ff


## Quanto este atleta cansa (multiplica o desgaste): fôlego alto cansa menos.
func fator_desgaste(cfg: ConfigPerfis) -> float:
	return lerpf(cfg.fator_desgaste.x, cfg.fator_desgaste.y, folego)


## Ajustes do humor no ConfigBot (devolve uma cópia; o original do nível fica intacto).
func config_bot(base: ConfigBot, cfg: ConfigPerfis, papel := -1) -> ConfigBot:
	var libero := papel == ContextoJogo.Papel.LIBERO
	if not cfg.ajustes_humor.has(String(humor)) and not libero:
		return base
	var c: ConfigBot = base.duplicate()
	if libero:
		# Todo líbero mergulha mais que os outros nas bolas em que chegaria no limite.
		c.folga_prefere_peixinho = maxf(c.folga_prefere_peixinho, cfg.folga_peixinho_libero)
	if not cfg.ajustes_humor.has(String(humor)):
		return c
	var ajustes: Dictionary = cfg.ajustes_humor[String(humor)]
	for k: String in ajustes:
		var multiplica := k.begins_with("*")
		var nome := k.trim_prefix("*")
		if not nome in c:
			push_warning("Humor %s: ConfigBot não tem '%s'" % [humor, nome])
			continue
		var v: Variant = ajustes[k]
		c.set(nome, c.get(nome) * v if multiplica else v)
	return c


## Visual: tênis pela velocidade, meias pelo pulo, faixa na cabeça na cor do humor e
## largura do corpo pela força.
func aplicar_aparencia(ap: AparenciaAtleta, cfg: ConfigPerfis) -> void:
	ap.cor_tenis = COR_TENIS_LENTO.lerp(COR_TENIS_RAPIDO, velocidade)
	ap.cor_meia = COR_MEIA_BAIXO.lerp(COR_MEIA_ALTO, pulo)
	ap.meias_longas = pulo >= 0.6
	ap.largura = lerpf(cfg.largura_por_forca.x, cfg.largura_por_forca.y, forca)
	if HUMORES.has(humor) and humor != &"PADRAO":
		ap.cor_faixa = cor_humor(humor)
		ap.humor = humor
