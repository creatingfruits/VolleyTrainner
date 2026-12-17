## Parâmetros visuais do cenário "hora azul" (cores, sol, névoa, quantidades, medidas dos objetos).
## Usado por ConstrutorCenario (scripts/cenario/construtor_cenario.gd). Medidas em metros, ângulos em graus.
## Coordenadas iguais às de ConfigQuadra: origem no centro da quadra, rede em z=0, jogador em z>0 olhando para -Z.
class_name ConfigCenario
extends Resource

@export_group("Céu")
@export var cor_ceu_zenite := Color("3b4a6b")
@export var cor_ceu_meio := Color("8e93b8")
@export var cor_ceu_horizonte := Color("d9c3b0")
@export var cor_abaixo_horizonte := Color("4a5170")
## Altura (em seno do ângulo) onde termina a faixa quente do horizonte.
@export var altura_faixa_quente := 0.10
## Altura onde o lavanda vira azul do zênite.
@export var altura_meio := 0.45
@export var cor_nuvem := Color("a9a8c4")
@export var cor_nuvem_sombra := Color("626a8e")
@export_range(0.0, 1.0) var cobertura_nuvens := 0.48
@export_range(0.0, 1.0) var opacidade_nuvens := 0.55
@export var escala_nuvens := 1.6
## Brilho quente extra na direção do sol (fraco: o sol já está quase se pondo).
@export var forca_brilho_sol := 0.35

@export_group("Sol")
## Elevação baixa = fim de tarde (sombras longas).
@export var elevacao_sol := 11.0
## Direção de onde vem a luz, girando a partir de -Z (lado do adversário) para -X.
@export var azimute_sol := 38.0
@export var cor_sol := Color("c9c6dd")
@export var energia_sol := 0.45
@export var distancia_max_sombra := 40.0
@export var desfoque_sombra := 2.0

@export_group("Ambiente e névoa")
@export var cor_ambiente := Color("5a6688")
@export var energia_ambiente := 0.7
## 0 = só a cor de ambiente, 1 = só o céu.
@export_range(0.0, 1.0) var contribuicao_ceu_ambiente := 0.45
@export var cor_nevoa := Color("6c7496")
@export var nevoa_inicio := 30.0
@export var nevoa_fim := 260.0
@export var nevoa_curva := 1.3
@export_range(0.0, 1.0) var nevoa_afeta_ceu := 0.0
## Ajustes de imagem do Environment (funcionam no Compatibility). O pós-processo pixelado vem depois.
@export var ajuste_brilho := 1.0
@export var ajuste_contraste := 0.92
@export var ajuste_saturacao := 0.80
## Environment.ToneMapper: 0 Linear, 1 Reinhard, 2 Filmic, 3 ACES, 4 AgX.
@export var tonemap := 2
@export var exposicao := 1.0

@export_group("Chão")
## Concreto dentro da quadra e da zona livre.
@export var cor_concreto := Color("7f828e")
## Concreto fora da zona livre (um pouco mais escuro).
@export var cor_concreto_fora := Color("666a78")
## Pintura da quadra (dentro das linhas), levemente azulada.
@export var cor_quadra := Color("707890")
@export var cor_linha := Color("eef0f6")
@export_range(0.0, 1.0) var variacao_concreto := 0.12
## Juntas de dilatação do concreto (só fora da quadra).
@export var espaco_juntas := 3.0
## Largura mínima das linhas em pixels (para continuarem legíveis de longe com resolução baixa).
@export var linha_min_pixels := 1.2
## Chão da rua (asfalto) além do alambrado.
@export var cor_rua := Color("4a4e5e")
## Margem de chão além do alambrado (laterais e atrás do jogador).
@export var margem_chao := 60.0

@export_group("Rede")
@export var cor_poste := Color("3c4256")
## Quanto o poste da rede passa acima da fita superior.
@export var sobra_poste_rede := 0.12
@export var cor_malha := Color("1d2130")
@export var cor_fita := Color("f2f3f7")
@export var largura_fita_superior := 0.07
@export var largura_fita_inferior := 0.05
@export var tamanho_quadrado_malha := 0.10
@export var espessura_fio_malha := 0.008
## Opacidade da malha "média" quando os quadrados ficam menores que um pixel.
@export_range(0.0, 1.0) var opacidade_malha_longe := 0.62
## Faixas laterais brancas sobre as linhas laterais.
@export var largura_faixa_lateral := 0.05
## Antena: diâmetro visual (o real é 1 cm, fica invisível em resolução baixa).
@export var diametro_antena_visual := 0.02
@export var segmento_antena := 0.10
@export var cor_antena_a := Color("d23a3a")
@export var cor_antena_b := Color("f2f3f7")

@export_group("Alambrado")
## Distância do alambrado além da zona livre.
@export var folga_alambrado := 2.0
@export var altura_alambrado := 3.5
@export var espaco_postes_alambrado := 3.0
@export var cor_alambrado := Color("8d93a8")
@export var tamanho_losango := 0.06
@export var espessura_arame := 0.004
@export_range(0.0, 1.0) var opacidade_alambrado_longe := 0.22
@export var diametro_poste_alambrado := 0.06
@export var cor_poste_alambrado := Color("4a5063")

@export_group("Postes de luz")
## Quantidade de postes (distribuídos nas duas laterais, por fora do alambrado).
@export var quantidade_postes := 6
@export var altura_poste_luz := 7.0
@export var diametro_poste_luz := 0.16
@export var comprimento_braco := 1.2
## Quantos postes têm luz dinâmica de verdade (o resto só brilha). Compatibility: poucas luzes por objeto.
@export var luzes_dinamicas_postes := 4
@export var cor_lampada := Color("e8f0ff")
@export var energia_emissao_lampada := 3.0
@export var energia_luz_poste := 2.6
@export var alcance_luz_poste := 16.0
@export var angulo_luz_poste := 55.0

@export_group("Máquinas de bebida")
@export var quantidade_maquinas := 3
@export var tamanho_maquina := Vector3(1.0, 1.85, 0.75)
## Lado das máquinas: 1 = direita (x>0), -1 = esquerda. Ficam encostadas no alambrado.
@export var lado_maquinas := 1.0
## z da primeira máquina; as outras seguem em -Z.
@export var z_primeira_maquina := -3.0
@export var cor_corpo_maquina := Color("9a9fb0")
@export var cor_painel_frio := Color("e8f0ff")
@export var cor_painel_vermelho := Color("c4505a")
## Índice da máquina com painel avermelhado (-1 = nenhuma).
@export var maquina_vermelha := 1
@export var energia_emissao_maquina := 1.15
@export var linhas_garrafas := 4
@export var garrafas_por_linha := 7
## Luzes omni na frente das máquinas (contam no limite de luzes).
@export var luzes_maquinas := 2
@export var energia_luz_maquina := 0.8
@export var alcance_luz_maquina := 4.5

@export_group("Banco e mochilas")
## O banco fica do lado oposto às máquinas, encostado no alambrado.
@export var z_banco := -4.0
@export var comprimento_banco := 2.2
@export var cor_banco := Color("6e5f58")
@export var cor_ferro := Color("3a3f50")
@export var quantidade_mochilas := 3
@export var cores_mochilas: Array[Color] = [Color("2e3a5c"), Color("5a5e6e"), Color("7a4d52")]

@export_group("Prédios")
@export var semente := 7
@export var predios_por_fileira := 14
@export var altura_predio_min := 9.0
@export var altura_predio_max := 28.0
@export var largura_predio_min := 8.0
@export var largura_predio_max := 18.0
## Distância das fileiras de prédios (atrás do jogador e nas laterais), a partir do centro.
@export var distancia_predios_fundo := 42.0
@export var distancia_predios_lateral := 40.0
@export var cor_predio_a := Color("272c40")
@export var cor_predio_b := Color("3b4057")
@export var cor_janela_apagada := Color("1a1e2c")
@export var cor_janela_quente := Color("e8c48a")
@export var cor_janela_fria := Color("cfdcf5")
@export_range(0.0, 1.0) var fracao_janelas_acesas := 0.09
@export_range(0.0, 1.0) var fracao_janelas_quentes := 0.6
@export var energia_janela := 1.4
@export var tamanho_andar := Vector2(3.2, 3.0)

@export_group("Rio")
## Distância entre a linha de fundo do adversário e a margem do rio (além do alambrado).
@export var folga_rio := 4.0
@export var largura_rio := 38.0
@export var cor_agua_funda := Color("252b40")
@export var cor_mureta := Color("596075")
## Guarda-corpo (grade) na beira do rio: deixa ver a água por baixo/entre as barras.
@export var altura_mureta := 1.0
@export var altura_meio_fio := 0.2
@export var espaco_postes_grade := 2.0
@export var velocidade_ondas := 0.35
@export var escala_ondas := 0.6
@export var forca_ondas := 0.08
@export var predios_outra_margem := 18
## Nível da água abaixo do chão da quadra.
@export var profundidade_agua := 0.45
## Comprimento (ao longo de X) do rio e da outra margem.
@export var extensao_rio := 500.0
