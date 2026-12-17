## Testes básicos do projeto (Etapa 0).
extends CasoTeste


func test_versao_do_projeto_bate_com_arquivo_version() -> void:
	var arquivo := FileAccess.get_file_as_string("res://VERSION").strip_edges()
	verificar_igual(ProjectSettings.get_setting("application/config/version"), arquivo,
		"versão em project.godot igual ao arquivo VERSION")


func test_renderer_e_compatibility() -> void:
	verificar_igual(ProjectSettings.get_setting("rendering/renderer/rendering_method"),
		"gl_compatibility", "renderer Compatibility (Android + Web)")


## Garante que todo script do jogo compila (erros de digitação quebram o APK).
func test_todos_os_scripts_compilam() -> void:
	for pasta in ["res://scripts", "res://ui", "res://tools"]:
		_checar_pasta(pasta)


func _checar_pasta(pasta: String) -> void:
	for sub in DirAccess.get_directories_at(pasta):
		_checar_pasta(pasta + "/" + sub)
	for arquivo in DirAccess.get_files_at(pasta):
		if arquivo.ends_with(".gd"):
			var s: GDScript = load(pasta + "/" + arquivo)
			verificar(s != null and s.can_instantiate(), "compila: " + pasta + "/" + arquivo)
