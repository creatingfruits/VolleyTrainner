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
| Botões | Só um botão grande de **AÇÃO** (o nome muda: SACAR, RECEBER, LEVANTAR, PULAR, ATACAR, BATER, BLOQUEAR), o **MERGULHO** e até 2 botões pequenos que aparecem quando precisam (tipo de saque / altura e 2ª bola) | J / K / L / Espaço |
| Saque | Troque o tipo no botão pequeno (**BAIXO / CIMA / VIAGEM**), mire, **segure SACAR** (a barra enche) e **solte na faixa dourada**. O personagem lança e bate sozinho | L (segurar/soltar) |
| Manchete | **RECEBER** quando a bola estiver chegando (o tempo fica mais lento e o corpo é puxado de leve até a bola): sai no melhor ponto e vai para o levantador (no 3º toque, para a mira) | J |
| Levantamento | **LEVANTAR** quando a bola estiver chegando. A direção vale para onde você **olha** (esquerda, direita, curta, de costas); os botões pequenos trocam a altura (**RÁPIDA / MÉDIA / ALTA**) e ligam a **2ª BOLA** | K |
| Ataque | Corra para a rede, **segure PULAR/ATACAR** (carrega o pulo) e **solte** para saltar. No ar fica em câmera lenta: mire; a cortada sai sozinha no melhor ponto, ou **aperte BATER de novo** para bater na hora | L |
| Bloqueio | Perto da rede com a bola do adversário (pode andar de lado): o botão de ação vira **BLOQUEAR** (segure e solte) | L |
| Pedir a bola | Atacante: **BOLA!** (ou correr para a rede depois do passe) e o levantador procura você | — |
| Mergulho | **MERGULHO** na direção do joystick | Shift |

O botão de ação pisca quando há uma jogada para fazer. Um **anel em volta da bola** mostra onde ela está e a distância até a sua mão (dourado = já dá para alcançar); com a bola fora da tela, uma seta aponta para ela.

### Novidades da v0.12

- **Atributos:** todo atleta tem altura (bloqueio e alcance), força (saque e ataque), pulo, velocidade
  e fôlego. Os bots são sorteados a cada partida; o seu você monta em **MEU ATLETA** (menu ou
  Configurações), dividindo os pontos entre os atributos.
- **Humores:** o levantador pode ser PADRÃO, AGRESSIVO (passa e ataca de segunda nos buracos),
  INSEGURO (levanta mais para quem acerta mais), TÁTICO (inventa jogadas), VELOZ ou CONSERVADOR;
  os pontas podem ser CANHÃO, MALANDRO ou FRIO; o líbero, VOADOR ou LEITOR.
- **Visual de cada um:** etiqueta com papel e humor (na cor do humor), faixa na cabeça na cor do humor,
  cara de descanso diferente, tênis pela velocidade, meias pelo pulo e corpo mais largo pela força.
  A tela **TIMES** (no começo da partida e na pausa) mostra o cartão de cada atleta.
- **Cansaço:** quanto mais longo o rally, mais cansados (e lentos, e fracos) ficam todos; descansam
  entre os pontos e entre os sets. Barra de **FÔLEGO** no canto da tela.
- **Partidas de 1, 3 ou 5 sets** (menu ou Configurações > Partida).
- **Levantador mais esperto:** passa de segunda quando vê um buraco grande, larga de leve quando
  levanta pulando perto da rede e (agressivo) ataca a segunda bola.
- **Bloqueio justo:** os bots usam a mesma "parede de mãos" do jogador.
- **Líbero mergulha mais** nas bolas em que não chegaria correndo; bola que bate no bloqueio é
  disputada pelos dois times; bola de meio chega a tempo para o atacante.

### Novidades da v0.11.1

- **Bloqueio como antes:** segure AÇÃO na rede para carregar e solte para pular (sem pulo automático).
  As mãos agora são uma "parede" (largura das mãos e altura dos antebraços), mais fácil de acertar.
- **Bola na cabeça:** ao RECEBER uma bola que passaria por cima da manchete, o jogador recebe de toque
  e manda para o levantador.
- **Menos ímã:** o puxão na recepção e no levantamento ficou bem fraco (e o alcance um pouco menor).
- **Peixinho:** joga a bola para cima e perto, dando tempo de um colega pegar.
- **Bola no corpo:** sobe em vez de voar longe.

### Novidades da v0.11

- **Menos botões:** na partida ficam só AÇÃO, RECEBER e MERGULHO (e "BOLA!" quando dá para pedir).
  O golpe sai da mira: perto da rede = finta, ângulo fechado = corte, na mão de fora do bloqueio =
  explorar, senão cortada forte. Os botões antigos voltam em Configurações > Controles (avançado).
- **Levantamento livre:** a bola vai para onde você olha (olhando para cima, virar para o lado escolhe
  o ponto junto da rede; olhando para o chão, o ponto olhado). A altura sai da distância. Olhar para
  o chão do outro lado = bola de segunda.
- **Bloqueio assistido:** apertou AÇÃO na rede com a bola do outro lado, o pulo sai sozinho na hora do
  ataque, e o corpo vai para a frente do atacante.
- **Recepção de corte controlável:** a recepção não vai mais para o outro lado (a contagem de toques
  do adversário era usada para o seu time).
- **Bots:** socorrem quando você não aperta a tempo; passada de ataque de verdade e salto mais alto.
- **Vozes:** bem menos falas e só nas horas certas.
- **Assistir:** o atleta do jogador não fica mais invisível.

### Novidades da v0.10

- **Ataque muito mais forte e rápido** (até ~95 km/h) e mira mais precisa. Tipos de golpe no botão pequeno: **CORTADA**, **EXPLORAR** (bate na mão de fora do bloqueio e a bola espirra para fora), **CORTE** (diagonal curtinha) e **MEIA** (bola de meia no fundo), além da **FINTA**. A mira mostra se vai na **DIAGONAL**, **PARALELA**, **MEIO** ou **FORA**.
- Hitbox dos jogadores: bloqueio passivo (a bola bate nas mãos de quem está no ar na rede) e bola que bate no corpo.
- Levantamento procura você e sobe um pouco mais alto quando é para o jogador; toque mais preciso; nova jogada **bola chutada** na ponta.
- Animações baseadas nos vídeos de 4x4: base de defesa mais baixa e larga, braço em "arco e flecha" na cortada, câmera em 1ª pessoa que afunda no pouso e inclina ao correr de lado.
- **Pausa** (botão II, voltar do celular ou sair do app) com continuar, configurações, como jogar, reiniciar e menu.
- **Configurações** salvas no aparelho: qualidade gráfica (leve/equilibrada/bonita), efeitos, tremor, câmera lenta, balanço da cabeça, sensibilidade, inverter olhar, tamanho dos botões, vibração, FPS e 4 volumes.
- Menu principal redesenhado.
- **Vozes dos jogadores** gravadas na ElevenLabs (3 vozes, 18 frases): "Minha!", "Deixa!", "Bola!", "De graça!", "Finta!", "Bloqueio duplo!", "Pega!", "Desgraçado!", "Fora!", "Cobre!", "Tá dentro!"… Sons das batidas com eco da quadra.

### Novidades da v0.9

- O levantador **levanta para você**: antes quase nunca, agora divide o jogo e prioriza quem pede **BOLA!** (botão ou correndo para a rede). Aviso **SUA BOLA!** e marca **IR ATACAR** no chão.
- Jogadas combinadas nos dois times: bola de **meia**, bola de **tempo** (rápida na frente ou nas costas do levantador) e **isca** correndo no meio; o levantador alterna os atacantes.
- Bloqueio do levantador andando de lado na rede não vira mais cortada.
- Animações novas (passada com braços, pouso amortecido, bloqueio invadindo, passinho lateral, comemorações variadas), bola que amassa ao bater, feixes de luz nos postes, poeira corrigida, pausa de impacto na cortada forte.
- Correções: bola que voltava pela fita dava 3 toques novos, saque flutuante do jogador, sacador trocava a cada ponto, recepções contadas a mais nas estatísticas.

### Novidades da v0.8

- Botão fixo **RECEBER** (manchete) sempre na tela.
- **Modo ASSISTIR** no menu: os bots jogam sozinhos e você controla uma câmera livre (vistas prontas: arquibancada, atrás de cada time, aérea, bola, atleta).
- Saque: sem travadas, mira certeira, saque **flutuante** de verdade (a bola balança no ar), saque **por cima** forte e saques mais fortes.
- Bots mais inteligentes: recepção, cobertura de bloqueio, ataque nos espaços vazios.
- Visual: sombras, poeira, rede que balança, estrelas, torcida e vinheta.

### Novidades da v0.7 (mais jogadas, mais vida)

- Atacante escolhe **força**, **efeito** (reto/esq/dir/baixo) e **finta**; levantador tem os botões de altura e 2ª bola sempre visíveis.
- Bots mais criativos: levantamentos variados, segunda bola, ataques simultâneos e de fundo.
- Animações, rostos e reações (comemorar/lamentar) novos; sons e efeitos visuais para finta, cortada, bloqueio, levantamento, recepção e ponto.

### Novidades da v0.6 (jogo mais legível, menos botões)
- **Campo de visão maior** (90°): dá para ver a bola e a rede juntas, inclusive no salto.
- **Bola maior** (só o desenho) e **anel guia em volta dela**, com a distância até a sua mão (dourado = já dá para alcançar). Bola fora da tela: uma **seta** na borda aponta para ela. Uma marca suave no chão mostra onde ela vai cair.
- **Pulo mais alto** e a batida acontece mais **à frente do corpo** (a bola fica sempre na sua frente).
- **Toque e manchete:** alcance maior, **câmera lenta** enquanto a bola chega e um **ímã de posição** que puxa o corpo de leve até o ponto certo. Ao apertar, você assume a bola ("minha!").
- **Controles simplificados:** um único botão de **AÇÃO** que muda sozinho (SACAR, RECEBER, LEVANTAR, PULAR, ATACAR, BATER, BLOQUEAR), mais o **MERGULHO** e até 2 botões pequenos (tipo de saque / altura do levantamento e 2ª bola). A direção do levantamento vem do olhar.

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
As vozes dos jogadores (`assets/vozes/`) foram geradas na ElevenLabs pelo dono do projeto (ver `assets/vozes/LEIA-ME.md`).
