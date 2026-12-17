# Especificação (resumo fiel do pedido do dono, 17/12/2026)

## Objetivo
Treinar vôlei real pelo celular: leitura de jogada, antecipação, reação/timing (salto, bloqueio, ataque),
decisão sob pressão, fundamentos (recepção, levantamento, ataque, bloqueio), rotação e posicionamento.
Realismo na física, proporções, tempos e comportamento; visual estilizado. Sem física de arcade.

## Restrições
- Dono só tem celular: tudo via GitHub Actions (APK debug + Release incremental, Web no Pages, testes headless, screenshots com xvfb/Mesa).
- Single-player offline com bots; sem online/login/anúncios/compras. Câmera em 1ª pessoa na altura dos olhos (configurável).
- Godot 4.x, GDScript, Compatibility, 60 fps em celular intermediário. Sem assets pagos; só CC0 com fonte no README.
- Touch padrão; mouse/teclado só para depuração.

## Realismo
- Quadra 18×9 m, linha de ataque a 3 m, zona livre, antenas. Rede 2,43 (M) / 2,24 (F) / personalizada.
- Bola ~21 cm, ~270 g, gravidade real, arrasto, flutuação (float) e viagem configuráveis; ataque 50–80 km/h configurável.
- Sombra da bola sempre visível. Jogadores com proporções reais; altura, alcance, impulsão configuráveis.
- Tempos reais (levantamento, janela de salto, deslocamento com aceleração, sem teleporte).
- Regras: 3 toques, bloqueio não conta, invasão, rede, dois toques e condução (tolerância configurável).

## Bots
Corpo low-poly com animação procedural legível (passada, armada, ombro/tronco, olhar, levantador sob a bola).
Atacantes com tendências configuráveis (diagonal, paralela, largada, explorar bloqueio) e sinais corporais coerentes.
Levantador decide pela qualidade do passe (A/B/C). Companheiros cobrem e chamam a bola ("minha!").
Dificuldade: iniciante, intermediário, avançado.

## Controles
Joystick esquerdo (mover); direita: arrastar para olhar + botões contextuais (saltar, toque, manchete, ataque, bloqueio, chamar).
Assistência de movimento por modo. Sensibilidade, FOV, canhoto, tamanho/opacidade dos botões configuráveis.

## Modos
1. **4x4 (principal)**: levantador fixo na rede + 3 no fundo (pontas atacam, meio = líbero). Sem rotação (configurável).
   Escolha de posição. Bloqueio simples/duplo configurável. Sets configuráveis. Estatísticas por fundamento no fim.
2. Defesa/Leitura de ataque (câmera lenta de leitura opcional; feedback com o sinal corporal).
3. Recepção de saque (por baixo, tático, flutuante, viagem; passe A/B/C).
4. Levantamento (escolha de atacante, altura/velocidade pelo gesto; precisão e adequação ao bloqueio).
5. Bloqueio (erro de timing em ms, posição das mãos).
6. Ataque (passada, timing do salto, escolha contra bloqueio).
7. Rotação e posicionamento 6x6 (pausa, mover, diagrama explicando o erro).
8. Partida 6x6 completa com rotação oficial (por último).

## Progresso
Salvamento local: histórico por modo, acertos, reação média, erro de timing, evolução diária.
Resumo da sessão com ponto fraco e sugestão de treino. Sessões de 5–10 min.

## Arte
Low-poly 3D pixelado (resolução interna 1/3–1/4, nearest, posterização, dithering opcional, contorno nos jogadores).
"Hora azul": céu azul-acinzentado/lavanda com faixa quente suave, névoa, sombras longas azuladas, baixo contraste.
Quadra externa urbana: concreto, alambrado, postes acendendo, prédios, rio/canal, máquinas de bebida, bancos, mochilas.
Times dessaturados (azul-marinho vs cinza-claro). **Bola amarela/branca quente, nítida, com contorno; escondida atrás
de jogadores (decisão do dono 17/12)**. UI minimalista, fonte pixel, azul-marinho + dourado.

## Etapas
0 CI/CD · 1 quadra+cenário+shader+física+câmera+touch · 2 4x4 base · 3 4x4 completo · 4 treinos isolados ·
5 menus/config/progresso/polimento · 6 rotação e 6x6. Ao fim de cada etapa: resumo simples, links e o que testar.
