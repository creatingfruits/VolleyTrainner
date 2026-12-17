## Limiares das estatísticas: notas da recepção, qualidade dos contatos e as metas
## usadas para achar o "ponto mais fraco". Tudo simples e fácil de explicar ao jogador.
class_name ConfigEstatisticas
extends Resource

@export_group("Recepção")
## Peso de cada nota no cálculo da média (escala 0–3, padrão do vôlei).
@export var peso_recepcao := {"A": 3.0, "B": 2.0, "C": 1.0, "ERRO": 0.0}

@export_group("Qualidade do contato (0–1)")
@export var contato_perfeito := 0.8
@export var contato_bom := 0.55
@export var contato_regular := 0.3

@export_group("Timing")
## Até quantos ms de diferença o salto conta como "no tempo".
@export var timing_no_tempo_ms := 40.0

@export_group("Metas do ponto fraco")
## Lances mínimos de um fundamento para ele entrar na avaliação.
@export var minimo_lances := 3
@export var meta_recepcao_media := 2.0
@export var meta_saque_erro_max := 0.2
@export var meta_ataque_aproveitamento := 0.4
@export var meta_levantamento_virou_ataque := 0.7
@export var meta_defesa_sucesso := 0.5
@export var meta_timing_ms := 80.0
@export var meta_posicionamento_m := 1.0
@export var meta_leitura_acerto := 0.6
## Nota máxima de um fundamento (evita divisão por zero quando não há erro).
@export var nota_teto := 2.0
