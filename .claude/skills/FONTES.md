# Fontes das skills instaladas

Baixadas em 17/12/2026. Conteúdo revisado antes de instalar (sem hooks, sem envio de dados, sem instruções suspeitas). Cada pasta mantém o arquivo de licença original.

| Skill | Repositório de origem | Commit | Licença | Para que serve |
|---|---|---|---|---|
| engine-guide | https://github.com/htdt/godogen (`skills/engine-guide`) | 07eaa1d11e82dc15bfdee1fcda994ec09cb6d965 | MIT | Guia de Godot 4 + GDScript para agentes: cenas geradas por script, armadilhas silenciosas (ex.: `SurfaceTool.generate_normals()`), e captura headless de prints/vídeo com `--write-movie`. |
| 3d-essentials | https://github.com/jame581/GodotPrompter (`skills/3d-essentials`) | 27fb5b28aadc795f4bc5a1aac2c20ee5406c24ee | MIT | Materiais, luzes, sombras, ambiente, neblina, LOD e decalques em 3D no Godot 4.3+. |
| shader-basics | https://github.com/jame581/GodotPrompter (`skills/shader-basics`) | 27fb5b28aadc795f4bc5a1aac2c20ee5406c24ee | MIT | Linguagem de shader do Godot, receitas 2D/3D, pós-processamento (SubViewport, Compositor) e pré-compilação. |
| godot-testing | https://github.com/jame581/GodotPrompter (`skills/godot-testing`) | 27fb5b28aadc795f4bc5a1aac2c20ee5406c24ee | MIT | Testes automatizados com GUT e gdUnit4 (TDD, execução por linha de comando/CI). |
| export-pipeline | https://github.com/jame581/GodotPrompter (`skills/export-pipeline`) | 27fb5b28aadc795f4bc5a1aac2c20ee5406c24ee | MIT | Exportação (Web, Android, desktop), presets, assinatura e CI/CD com GitHub Actions. |
| game-feel | https://github.com/gamedev-skills/awesome-gamedev-agent-skills (`skills/disciplines/game-feel`) | 70affc740b0922045f13f673e582c9605b3e7069 | Apache-2.0 (LICENSE + NOTICE) | "Sensação" do jogo: tremor de câmera, hit-stop, squash & stretch, tweens e feedback de impacto. |
| blender-core | https://github.com/EL4CTEO/blender-skills (`skills/blender-core`) | 164b01d081a3a45920402b527c0dddb4b02a3b14 | MIT | Rodar Blender (bpy) sem interface para modelar peças 3D por código; ponto de entrada das skills de Blender. |
| blender-export-pipelines | https://github.com/EL4CTEO/blender-skills (`skills/blender-export-pipelines`) | 164b01d081a3a45920402b527c0dddb4b02a3b14 | MIT | Exportar modelos do Blender em glTF/GLB para o Godot e conferir escala, UVs, materiais e animações. |

Observações:
- As skills do GodotPrompter citam outras skills do mesmo pacote (ex.: `web-export`, `mobile-development`) que não foram instaladas; dá para trazer depois se precisar.
- `blender-core` e `blender-export-pipelines` exigem Blender 5.2/5.3 instalado; os scripts delas (`scripts/*.py`) só devem rodar com Blender.
