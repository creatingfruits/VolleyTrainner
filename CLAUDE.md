# VolleyTrainner — contexto para sessões

- Responder em português do Brasil, linguagem simples (o dono só tem celular, não tem PC). Nunca pedir para ele rodar comandos.
- Godot 4.8 + GDScript, renderer Compatibility. Parâmetros em `data/*.tres`, nada de números soltos. Comentários em português.
- Validar localmente antes do push: `godot --headless --path . -s res://tests/run_tests.gd` e screenshots com
  `xvfb-run -a -s "-screen 0 1280x720x24" godot --path . --rendering-driver opengl3 -s res://tools/capturar.gd -- <pasta>`.
  Godot local: baixar de github.com/godotengine/godot-builds (releases) se faltar.
- CI: `.github/workflows/build.yml`. Release = versão do arquivo `VERSION` (uma por etapa; o APK é atualizado a cada push).
- Pages: o job `pages` empurra a versão Web para o ramo `gh-pages` (Settings > Pages > Deploy from branch gh-pages).
- Decisões do dono: bola fica ESCONDIDA atrás de jogadores (realismo); visual pixelado "hora azul" (ver `referencias/`).
- Etapas e requisitos completos: `docs/ESPECIFICACAO.md`.
- Proxy desta sessão: bloqueia API de secrets/variables/pages do GitHub e o domínio github.io; logs de jobs (`actions/jobs/<id>/logs`) e assets de release (`releases/assets/<id>` com Accept octet-stream) funcionam. `ci/debug.keystore` fica no repo por isso (chave de debug pública).
- Pré-teste Web local: exportar e abrir com Playwright/Chromium (`--use-angle=swiftshader`).
- Antena: 0,80 m acima da rede (FIVB). Cenário em `scripts/cenario/` (ConstrutorCenario cria o próprio WorldEnvironment e o sol).
- Etapa 2 (v0.3.0): Modo4x4 (`scripts/modes/modo_4x4.gd`) orquestra cérebros → atletas → bola → contatos → árbitro. Bots em `scripts/bots/` (referência sem gráficos: `simulador_rally.gd`). `tools/simular_partida.gd` joga uma partida inteira só com bots (CI roda). Para acelerar simulação: subir `physics_ticks_per_second` junto com `time_scale` (senão o passo da física cresce).
- Personagens: `CorpoAtleta` (esqueleto + IK, contorno como malha irmã — no Compatibility `next_pass`/POSITION não funcionam em malha com skin). Estilo original "toy" pedido pelo dono (referências em `referencias/personagens/`).
- Etapa 3 (v0.4.0): sons em `scripts/audio/som_jogo.gd` (WAVs gerados por `tools/gerar_sons.py`; SomJogo fica dentro do viewport do mundo). Estatísticas: `RegistroEstatisticas` (`scripts/modes/`) decide o resultado de cada fundamento e alimenta `Estatisticas`; `TelaResumo` + `Historico` (`user://historico.json`). Rede/invasão checadas em `Modo4x4._verificar_rede_e_invasao`; o CerebroBot define limites próprios, então o Modo4x4 reaplica `_limitar_ao_lado` depois (bots param antes da rede, só o humano erra).
- v0.5.0: ações "armadas" do humano (`Modo4x4.armar_jogador`, disparam no pico de `Contato.qualidade`); câmera lenta no ataque (não mexe no `time_scale` com `Sessao.autojogo`). Saque humano: `TipoSaque` + `Contato.iniciar_saque_humano/bater_saque_humano/prever_trajetoria`. Feedback visual em `FeedbackJogo` (sinal `Modo4x4.ponto_marcado`). `Sessao.ajudas_visuais` salvo em `user://config.cfg`. Playtest de controles: `tools/playtest_humano.gd` e `tools/playtest/controles_cena.gd` (teste `test_jogador_controles`).
- v0.6.0: UI com UM botão de ação (`Jogo._id_acao()` escolhe a ação lógica: ataque/manchete/toque; os ids antigos continuam como ações lógicas e no teclado) + `peixinho` + `chip_a`/`chip_b`. `GuiaBola` (anel/seta/distância da bola, 2D), `MarcaPrevisao` (onde a bola cai), ímã de posição (`Modo4x4._assistir_posicao`, `Atleta.empurrar`), câmera lenta também para toque/manchete armados. Bola maior só no visual (`Bola.escala_visual`). FOV 90. O playtest (`tools/playtest/humano.gd`) traduz ações lógicas para o botão de ação (`BOTAO_REAL`).
