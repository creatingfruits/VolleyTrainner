## Testes básicos do projeto (Etapa 0).
extends CasoTeste


func test_versao_do_projeto_bate_com_arquivo_version() -> void:
	var arquivo := FileAccess.get_file_as_string("res://VERSION").strip_edges()
	verificar_igual(ProjectSettings.get_setting("application/config/version"), arquivo,
		"versão em project.godot igual ao arquivo VERSION")


func test_renderer_e_compatibility() -> void:
	verificar_igual(ProjectSettings.get_setting("rendering/renderer/rendering_method"),
		"gl_compatibility", "renderer Compatibility (Android + Web)")
