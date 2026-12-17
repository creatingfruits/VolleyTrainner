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

## Controles (Partida 4x4 — v0.5)
| Ação | Celular | PC (depuração) |
|---|---|---|
| Andar | Arraste o dedo na metade esquerda (o joystick aparece onde você tocar) | W A S D |
| Olhar / mirar | Arraste na metade direita. A mira decide para onde vai a bola; um anel dourado no chão mostra onde ela vai cair | Mouse |
| Saque | Escolha **BAIXO / CIMA / VIAGEM**, mire, **segure SACAR** (a barra enche) e **solte na faixa dourada**. O personagem lança e bate sozinho | L (segurar/soltar) |
| Manchete | **MANCHETE** quando a bola estiver chegando: sai no melhor ponto e vai para o levantador (no 3º toque, para a mira) | J |
| Levantamento | **TOQUE** quando a bola estiver chegando. Antes, escolha **FRENTE / COSTAS / 2ª BOLA** e a altura (**RÁPIDA / MÉDIA / ALTA**); sem escolher, vale para onde você olha | K |
| Ataque | Corra para a rede, **segure ATAQUE** (carrega o pulo) e **solte** para saltar. No ar fica em câmera lenta: mire; a cortada sai sozinha no melhor ponto, ou **aperte ATAQUE de novo** para bater na hora | L |
| Bloqueio | Perto da rede, parado, com a bola do adversário: o botão vira **BLOQUEIO** (segure e solte) | L |
| Saltar | **SALTAR** (segurar = mais alto) | Espaço |
| Peixinho | **PEIXINHO** na direção do joystick | Shift |
| Chamar a bola | **MINHA!** | C |

O botão que pisca é a sugestão do momento (para aprender os comandos).

### Novidades da v0.5.1 (correções)
- Cortada, toque e manchete pegam bolas que passam um pouco longe da mão (antes passavam sem batida e o botão parecia travado).
- Apertar o botão de novo faz a ação **na hora** (cortada no ar, toque ou manchete), sem esperar.
- Toque/manchete ficam valendo 1,6 s; se a bola não chegar, o aviso diz **Cedo!** ou **Longe!**.

### Novidades da v0.5 (controles e feedback)
- **Saque:** escolha o tipo (POR BAIXO, POR CIMA, VIAGEM), mire com o olhar (arco pontilhado mostra o caminho) e segure SACAR para encher a barra de força; a faixa dourada é a força ideal.
- **Ataque:** segure ATAQUE para carregar o pulo, solte para saltar; no ar entra câmera lenta para mirar, e a cortada sai sozinha no melhor momento.
- **Pulo mais alto** (o tronco passa da rede) e a corrida de aproximação conta no salto.
- **Levantamento:** botões FRENTE, COSTAS, 2ª BOLA (largada de segunda) e altura (RÁPIDA/MÉDIA/ALTA). Toque e manchete "armam" e saem no melhor momento — acabou o "ruim" toda hora.
- **Bloqueio:** pule parado perto da rede quando a bola é do adversário.
- **Feedback (inspirado no Just Volleyball):** placar novo, avisos grandes (ACE!, CORTADA!, BLOQUEIO!, FORA...), marca onde a bola caiu, rastro em bolas fortes, tremor de câmera, anel do tempo para o toque, balões "MINHA!" dos colegas.
- Tela **Como jogar** e opção **Ajudas visuais** (liga/desliga anel e marcadores; ligada por padrão).
- Testes automáticos de controle (`tools/playtest_humano.gd`) acharam e corrigiram vários travamentos de botão.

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
