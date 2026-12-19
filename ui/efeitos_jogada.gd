## Efeitos visuais das jogadas especiais (finta, cortada forte, bloqueio, quebra de bloqueio,
## levantamento, segunda bola, recepção perfeita, ponto). Tudo é criado uma vez (bancos pequenos de
## ondas/textos, 3 explosões de partículas, 1 rastro) e só reaproveitado: nada de malha nova por jogada.
## Efeitos de IMPACTO ficam sempre; os de LEITURA (anéis/rastro de levantamento) respeitam `ajudas`.
class_name EfeitosJogada
extends Node3D

const OURO := DesenhoChao.COR_OURO
const CORAL := DesenhoChao.COR_CORAL
const BRANCO := DesenhoChao.COR_BRANCO
## Cor clara dos raios/estilhaços (branco puro some no fundo claro do céu).
const CLARO := Color("f4dd8e")

## Tamanho dos bancos reaproveitados.
const QTD_ONDAS := 5
const QTD_TEXTOS := 3
## Finta: ondinha suave (diâmetro m, duração s) e altura do texto acima da bola (m).
const FINTA_DIAMETRO := 0.9
const FINTA_DURACAO := 0.45
const FINTA_ALFA := 0.7
## Cortada forte: raios (diâmetro m: mín–máx pela força) e onda de choque.
const CORTADA_RAIOS_DIAMETRO := Vector2(1.1, 2.0)
const CORTADA_CHOQUE_DIAMETRO := Vector2(1.4, 2.6)
const CORTADA_DURACAO := 0.3
const CORTADA_CHOQUE_DURACAO := 0.42
## Bloqueio fechado e quebrado.
const BLOQUEIO_DIAMETRO := 2.2
const BLOQUEIO_DURACAO := 0.38
const QUEBRADO_DIAMETRO := 2.8
const QUEBRADO_DURACAO := 0.45
## Recepção perfeita: qualidade mínima, anel dourado.
const RECEPCAO_PERFEITA := 0.85
const RECEPCAO_DIAMETRO := 1.5
const RECEPCAO_DURACAO := 0.55
## Levantamento: tempo (s) do rastro dourado curto.
const TRILHA_LEVANTAMENTO_S := 0.7
## Segunda bola: ondinha pequena.
const SEGUNDA_DIAMETRO := 0.8
## Altura (m) do texto acima do ponto de contato.
const ALTURA_TEXTO := 0.45
## Ponto: onde nasce o confete (altura m) e quantas partículas por lado.
const PONTO_ALTURA := ExplosaoParticulas.CONFETE_ALTURA
const CONFETE_QTD_DELES := 16
## Tremor leve no ponto nosso (fração do trauma) fica por conta do FeedbackJogo.

var tremor: TremorCamera
var flash_tela: FlashTela
## Efeitos visuais ligados (configuração do jogador). Desligados, só os textos aparecem.
var visuais := true

var _ondas: Array[OndaImpacto] = []
var _textos: Array[TextoJogada] = []
var _vez_onda := 0
var _vez_texto := 0
var _confete_nosso: ExplosaoParticulas
var _confete_deles: ExplosaoParticulas
var _estilhaco: ExplosaoParticulas
var _faisca: ExplosaoParticulas
var _trilha: RastroBola
var _t_trilha := 0.0


func _init() -> void:
	for i in QTD_ONDAS:
		var o := OndaImpacto.new()
		add_child(o)
		_ondas.append(o)
	for i in QTD_TEXTOS:
		var t := TextoJogada.new()
		add_child(t)
		_textos.append(t)
	_confete_nosso = ExplosaoParticulas.new(ExplosaoParticulas.Tipo.CONFETE)
	_confete_nosso.definir_cores([OURO, BRANCO, CORAL, Color("f4dd8e")] as Array[Color])
	_confete_deles = ExplosaoParticulas.new(ExplosaoParticulas.Tipo.CONFETE, CONFETE_QTD_DELES)
	_confete_deles.definir_cores([CORAL, Color("b9bfcc")] as Array[Color])
	_estilhaco = ExplosaoParticulas.new(ExplosaoParticulas.Tipo.ESTILHACO)
	_estilhaco.definir_cores([BRANCO, OURO, CORAL] as Array[Color])
	_faisca = ExplosaoParticulas.new(ExplosaoParticulas.Tipo.FAISCA)
	_faisca.definir_cores([BRANCO, OURO] as Array[Color])
	for e in [_confete_nosso, _confete_deles, _estilhaco, _faisca]:
		add_child(e)
	_trilha = RastroBola.new()
	_trilha.vida_ponto = 0.45
	add_child(_trilha)
	set_process(false)


## Nó que a trilha do levantamento acompanha (a bola).
func seguir(no: Node3D) -> void:
	_trilha.seguir(no)


func _process(dt: float) -> void:
	if _t_trilha > 0.0:
		_t_trilha -= dt
		if _t_trilha <= 0.0:
			_trilha.desativar()
			set_process(false)


# ------------------------------------------------------------- jogadas
## Mostra o efeito da jogada. `forca` 0–1 e `qualidade` 0–1 vêm do golpe; `nosso` = time do jogador;
## `ajudas` = ajudas visuais ligadas (só afeta anéis/rastro de leitura).
func jogada(tipo: StringName, posicao: Vector3, forca: float, qualidade: float, nosso: bool,
		ajudas: bool) -> void:
	var cor := OURO if nosso else CORAL
	var f := clampf(forca, 0.0, 1.0)
	match tipo:
		&"finta":
			_onda(posicao, BRANCO, OndaImpacto.Estilo.ANEL, FINTA_DIAMETRO, FINTA_DURACAO, FINTA_ALFA)
			_texto("FINTA!", posicao, cor)
		&"cortada_forte":
			_onda(posicao, CLARO, OndaImpacto.Estilo.RAIOS,
				lerpf(CORTADA_RAIOS_DIAMETRO.x, CORTADA_RAIOS_DIAMETRO.y, f), CORTADA_DURACAO)
			_onda(posicao, cor, OndaImpacto.Estilo.ANEL,
				lerpf(CORTADA_CHOQUE_DIAMETRO.x, CORTADA_CHOQUE_DIAMETRO.y, f), CORTADA_CHOQUE_DURACAO,
				lerpf(0.5, 0.9, f))
			if visuais: _faisca.disparar(posicao)
		&"bloqueio_ponto":
			_onda(posicao, CLARO, OndaImpacto.Estilo.RAIOS, BLOQUEIO_DIAMETRO, BLOQUEIO_DURACAO)
			_onda(posicao, cor, OndaImpacto.Estilo.ANEL, BLOQUEIO_DIAMETRO * 1.2, BLOQUEIO_DURACAO * 1.3)
			if visuais: _faisca.disparar(posicao)
			_texto("BLOQUEIO!", posicao, cor)
		&"bloqueio_toque":
			_onda(posicao, BRANCO, OndaImpacto.Estilo.ANEL, FINTA_DIAMETRO, FINTA_DURACAO, FINTA_ALFA)
		&"bloqueio_explorado":
			# Bola na mão de fora do bloqueio e para fora: o mérito é de quem atacou.
			_onda(posicao, CLARO, OndaImpacto.Estilo.RAIOS, QUEBRADO_DIAMETRO, QUEBRADO_DURACAO)
			if visuais: _faisca.disparar(posicao)
			_texto("EXPLOROU O BLOQUEIO!", posicao, CORAL if nosso else OURO)
		&"corte":
			_onda(posicao, cor, OndaImpacto.Estilo.ANEL, SEGUNDA_DIAMETRO, FINTA_DURACAO)
			_texto("CORTE!", posicao, cor)
		&"meia":
			_onda(posicao, BRANCO, OndaImpacto.Estilo.ANEL, FINTA_DIAMETRO, FINTA_DURACAO, FINTA_ALFA)
			_texto("BOLA DE MEIA!", posicao, cor)
		&"bola_no_corpo":
			_onda(posicao, BRANCO, OndaImpacto.Estilo.RAIOS, FINTA_DIAMETRO, FINTA_DURACAO)
			_texto("NO CORPO!", posicao, BRANCO)
		&"bloqueio_quebrado":
			_onda(posicao, CLARO, OndaImpacto.Estilo.RAIOS, QUEBRADO_DIAMETRO, QUEBRADO_DURACAO)
			_onda(posicao, cor, OndaImpacto.Estilo.ANEL, QUEBRADO_DIAMETRO * 1.2, QUEBRADO_DURACAO * 1.2)
			if visuais: _estilhaco.disparar(posicao)
			_texto("BLOQUEIO QUEBRADO!", posicao, cor)
			if flash_tela != null and visuais:
				flash_tela.disparar(FlashTela.ALFA_QUEBRADO)
			if tremor != null:
				tremor.adicionar(TremorCamera.TRAUMA_BLOQUEIO)
		&"levantamento":
			if ajudas:
				_trilha.ativar(OURO)
				_t_trilha = TRILHA_LEVANTAMENTO_S
				set_process(true)
		&"segunda":
			_onda(posicao, cor, OndaImpacto.Estilo.ANEL, SEGUNDA_DIAMETRO, FINTA_DURACAO)
			_texto("2ª BOLA!", posicao, cor)
		&"recepcao":
			if ajudas and qualidade >= RECEPCAO_PERFEITA:
				_onda(posicao, OURO, OndaImpacto.Estilo.ANEL, RECEPCAO_DIAMETRO, RECEPCAO_DURACAO)
				_texto("PERFEITA!", posicao, OURO)


## Ponto: confete na quadra de quem marcou + clarão curto (só quando o ponto é nosso).
## `centro_quadra` = centro do lado vencedor no chão.
func ponto(centro_quadra: Vector3, nosso: bool) -> void:
	var alvo := centro_quadra + Vector3(0.0, PONTO_ALTURA, 0.0)
	if nosso:
		if visuais: _confete_nosso.disparar(alvo)
		if flash_tela != null and visuais:
			flash_tela.disparar(FlashTela.ALFA_PONTO)
	else:
		if visuais: _confete_deles.disparar(alvo)


func esconder_tudo() -> void:
	for o in _ondas:
		o.visible = false
	for t in _textos:
		t.visible = false
	_trilha.desativar()
	_t_trilha = 0.0


# ------------------------------------------------------------- internos
func _onda(p: Vector3, cor: Color, estilo: OndaImpacto.Estilo, diametro: float, duracao: float,
		alfa := 0.9) -> void:
	if not visuais:
		return
	var o := _ondas[_vez_onda]
	_vez_onda = (_vez_onda + 1) % _ondas.size()
	o.disparar(p, cor, estilo, diametro, duracao, alfa)


func _texto(txt: String, p: Vector3, cor: Color) -> void:
	var t := _textos[_vez_texto]
	_vez_texto = (_vez_texto + 1) % _textos.size()
	t.mostrar(txt, p + Vector3(0.0, ALTURA_TEXTO, 0.0), cor)


## Quantas ondas/textos estão na tela agora (para testes).
func ondas_ativas() -> int:
	var n := 0
	for o in _ondas:
		if o.visible:
			n += 1
	return n


func textos_ativos() -> Array[String]:
	var r: Array[String] = []
	for t in _textos:
		if t.visible:
			r.append(t.texto())
	return r


func trilha_ativa() -> bool:
	return _trilha.ativo()
