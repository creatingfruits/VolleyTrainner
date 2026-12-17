## Histórico local das sessões de treino (arquivo JSON no aparelho).
## Cada sessão: {data, modo, posicao, dificuldade, placar, venceu, metricas: {nome: valor}}.
## Se o arquivo faltar ou estiver corrompido, começa vazio (o corrompido é guardado à parte).
class_name Historico
extends RefCounted

const CAMINHO_PADRAO := "user://historico.json"
const VERSAO_ARQUIVO := 1
## Limite de sessões guardadas (as mais antigas saem primeiro).
const MAXIMO_SESSOES := 1000
const SUFIXO_CORROMPIDO := ".corrompido"
## "AAAA-MM-DD" = 10 primeiros caracteres da data ISO.
const TAMANHO_DIA := 10

var caminho: String
var sessoes: Array = []
## true se a última leitura achou um arquivo inválido.
var estava_corrompido := false


func _init(caminho_arquivo := CAMINHO_PADRAO) -> void:
	caminho = caminho_arquivo
	carregar()


func carregar() -> void:
	sessoes = []
	estava_corrompido = false
	if not FileAccess.file_exists(caminho):
		return
	var texto := FileAccess.get_file_as_string(caminho)
	var json := JSON.new()
	var dados: Variant = json.data if json.parse(texto) == OK else null
	if dados is Dictionary and dados.get("sessoes") is Array:
		for s in dados["sessoes"]:
			if s is Dictionary:
				sessoes.append(s)
		return
	estava_corrompido = true
	DirAccess.rename_absolute(caminho, caminho + SUFIXO_CORROMPIDO)


func salvar() -> bool:
	var f := FileAccess.open(caminho, FileAccess.WRITE)
	if f == null:
		push_warning("Histórico: não deu para gravar em %s" % caminho)
		return false
	f.store_string(JSON.stringify({"versao": VERSAO_ARQUIVO, "sessoes": sessoes}, "\t"))
	f.close()
	return true


## Acrescenta a sessão (põe a data de agora se faltar) e grava no arquivo.
func adicionar_sessao(sessao: Dictionary) -> void:
	var s := sessao.duplicate(true)
	if not s.has("data"):
		s["data"] = Time.get_datetime_string_from_system()
	sessoes.append(s)
	while sessoes.size() > MAXIMO_SESSOES:
		sessoes.pop_front()
	salvar()


## As n sessões mais recentes, da mais nova para a mais antiga.
func ultimas(n: int) -> Array:
	var r: Array = []
	for i in range(sessoes.size() - 1, maxi(sessoes.size() - n, 0) - 1, -1):
		r.append(sessoes[i])
	return r


## Média diária de uma métrica: [{dia: "AAAA-MM-DD", media, n}] em ordem de data.
## Procura a métrica em sessao["metricas"] e, se não achar, na própria sessão.
func evolucao_por_dia(metrica: String) -> Array:
	var por_dia := {}
	for s in sessoes:
		var v: Variant = _valor(s, metrica)
		if v == null:
			continue
		var dia := str(s.get("data", "")).substr(0, TAMANHO_DIA)
		if not por_dia.has(dia):
			por_dia[dia] = []
		por_dia[dia].append(float(v))
	var dias := por_dia.keys()
	dias.sort()
	var r: Array = []
	for dia in dias:
		r.append({"dia": dia, "media": Metricas.media(por_dia[dia]), "n": por_dia[dia].size()})
	return r


func _valor(s: Dictionary, metrica: String) -> Variant:
	var m: Variant = s.get("metricas", {})
	if m is Dictionary and (m.get(metrica) is float or m.get(metrica) is int):
		return m[metrica]
	if s.get(metrica) is float or s.get(metrica) is int:
		return s[metrica]
	return null


## Métricas guardadas por sessão: nome -> [fundamento, campo do valor, campo de quantos lances].
const METRICAS := {
	"saque_eficiencia": ["saque", "eficiencia", "tentativas"],
	"recepcao_media": ["recepcao", "media", "total"],
	"ataque_aproveitamento": ["ataque", "aproveitamento", "tentativas"],
	"ataque_eficiencia": ["ataque", "eficiencia", "tentativas"],
	"levantamento_virou_ataque": ["levantamento", "virou_ataque", "tentativas"],
	"defesa_aproveitamento": ["defesa", "aproveitamento", "tentadas"],
	"leitura_acerto": ["leitura", "aproveitamento", "total"],
}


## Monta a sessão a partir do resumo_jogador (Estatisticas). Só guarda métricas
## de fundamentos que tiveram lances (assim a evolução não mistura "0" com "não jogou").
static func sessao_de(resumo: Dictionary, modo: String, posicao: String, dificuldade: String,
		placar: String, venceu: bool) -> Dictionary:
	var metricas := {}
	for nome in METRICAS:
		var c: Array = METRICAS[nome]
		if resumo[c[0]][c[2]] > 0:
			metricas[nome] = resumo[c[0]][c[1]]
	metricas["bloqueio_pontos"] = resumo["bloqueio"]["pontos"]
	_metrica_amostras(metricas, "timing_ataque_ms", resumo["timing"]["ataque"], "media_ms")
	_metrica_amostras(metricas, "timing_bloqueio_ms", resumo["timing"]["bloqueio"], "media_ms")
	_metrica_amostras(metricas, "posicionamento_m", resumo["posicionamento"]["geral"], "media_m")
	return {
		"modo": modo, "posicao": posicao, "dificuldade": dificuldade,
		"placar": placar, "venceu": venceu, "metricas": metricas,
	}


static func _metrica_amostras(metricas: Dictionary, nome: String, dados: Dictionary,
		campo: String) -> void:
	if dados["n"] > 0:
		metricas[nome] = dados[campo]
