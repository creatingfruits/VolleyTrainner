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
