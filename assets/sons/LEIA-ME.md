# Sons do VolleyTrainner

Todos os arquivos `.wav` desta pasta são **gerados por síntese** pelo script `tools/gerar_sons.py`
(nada gravado, nenhum som de terceiros). Licença: **CC0 / domínio público**.

- Gerar de novo: `python3 tools/gerar_sons.py` (precisa de numpy e scipy). É determinístico:
  roda de novo e sai exatamente igual. `--analise` imprime duração, pico, RMS e centroide de cada som.
- Nome dos arquivos: `<evento>_<n>.wav` (n = variação). O `SomJogo` (`scripts/audio/som_jogo.gd`)
  carrega todas as variações de cada evento e sorteia uma a cada toque.
- Formato: WAV 16 bits mono, 44,1 kHz (voz, queda do peixinho e ponto perdido em 22,05 kHz;
  ambiente em 16 kHz, com laço marcado no próprio arquivo).
- A voz "MINHA!" é síntese por formantes (sem gravação de pessoa real).

- Jogadas especiais (finta, ataque_forte/fraco, bloqueio_paredao/toque/quebrado, levantamento, segunda, recepcao_boa/ruim, torcida_*) tocam por cima do som base; ligadas por `FeedbackJogo` ao sinal `Modo4x4.jogada_especial`.
- Contatos e quiques têm o "lugar" da quadra (ecos curtos dos prédios + cauda curta, `espaco()`), e a
  cortada forte ganha o chiado da bola cortando o ar (`chiado_ar()`).
