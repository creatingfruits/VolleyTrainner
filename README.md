# VolleyTrainner

Simulador de treino de vôlei 3D em primeira pessoa, para Android e navegador.
Foco em leitura de jogada, timing e decisão, com física, medidas e tempos do vôlei real.

## Jogar

| Onde | Link |
|---|---|
| **Navegador (celular ou PC)** | https://creatingfruits.github.io/VolleyTrainner/ (funciona depois que o repositório ficar público) |
| **APK Android** | Página de Releases: https://github.com/creatingfruits/VolleyTrainner/releases/latest |

### Instalar o APK no celular
1. Abra o link de **Releases** acima no navegador do celular.
2. Em **Assets**, toque em `VolleyTrainner-vX.Y.Z.apk` para baixar.
3. Abra o arquivo baixado. Na primeira vez, o Android avisa sobre "fontes desconhecidas":
   toque em **Configurações** → ative **Permitir desta fonte** (para o navegador ou gerenciador de arquivos) → volte e toque em **Instalar**.
4. Para atualizar, baixe o APK novo e instale por cima (os dados são mantidos).

## Controles (Partida 4x4 — v0.4)
| Ação | Celular | PC (depuração) |
|---|---|---|
| Andar | Arraste o dedo na metade esquerda (o joystick aparece onde você tocar) | W A S D |
| Olhar / mirar | Arraste o dedo na metade direita (a mira no centro da tela é para onde a bola vai) | Arrastar com o mouse |
| Saltar | **Segure SALTAR** para carregar (anel branco) e solte. Correr antes (passada) faz pular mais alto | Espaço |
| Manchete (recepção/defesa) | **MANCHETE** — a bola vai para o levantador; fique de frente para onde quer mandar | J |
| Toque (levantamento) | **TOQUE** — olhe para a esquerda/direita/trás para escolher o atacante; no ar perto da rede vira largada | K |
| Ataque / bloqueio | **ATAQUE** no ar: com passada = ataque na mira; parado perto da rede = bloqueio | L |
| Saque | **SACAR**: 1º toque lança a bola, 2º bate (salte entre os dois para saque viagem) | L |
| Peixinho | **PEIXINHO** na direção do joystick | Shift |
| Chamar a bola | **MINHA!** | C |

O botão que pisca é a sugestão do momento (para aprender os comandos).

### Novidades da v0.4 (Etapa 3)
- Bots com passada e pulo carregado no tempo certo, bloqueio duplo, cobertura e defesa que lê o corpo do atacante.
- O corpo do atacante adversário dá sinais (ombro, quadril, passada): aprenda a ler. Depois do rally aparece a dica.
- Encostar na rede e invadir (pé inteiro além da linha central) são faltas.
- Sons: batidas na bola, quique, rede, passos, apito, "MINHA!" e ambiente da cidade.
- Tela de resumo no fim: números por fundamento, timing do salto (cedo/atrasado em ms), posicionamento,
  leitura, ponto mais fraco e treino sugerido. O histórico fica salvo no aparelho.

## Como o projeto é construído
Tudo roda no GitHub Actions (`.github/workflows/build.yml`) a cada push na `main`:
testes automáticos → screenshots (renderização por software) → APK Android + versão Web →
Release com o APK e as screenshots → GitHub Pages.

- Motor: Godot 4.8, GDScript, renderer Compatibility.
- Testes: `tests/test_*.gd` (executor próprio em `tests/run_tests.gd`).
- `ci/debug.keystore` é a chave **de depuração** padrão do Android (senha pública `android`).
  Ela só assina APKs de teste e fica no repositório para que cada APK novo instale por cima do anterior.

## Pastas
`scenes/` cenas · `scripts/` lógica (`bots/`, `modes/`, `rules/`) · `shaders/` · `ui/` · `data/` configurações (.tres) ·
`tests/` · `tools/` utilitários de CI · `referencias/` imagens de referência visual.

## Créditos de assets
Nenhum asset externo até agora; tudo é gerado por código.
Os sons (`assets/sons/`) são sintetizados pelo próprio projeto (`tools/gerar_sons.py`) e são CC0.
