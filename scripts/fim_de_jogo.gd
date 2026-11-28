extends Control

# ============================================================================
# TELA DE FIM DE JOGO — ELEMENCATS (fim_de_jogo.gd)
# ============================================================================
# COMO COLOCAR SUA IMAGEM DE FIM DE JOGO:
#   - Abra a cena 'res://scenes/fim_de_jogo.tscn' na Godot.
#   - Clique no nó 'FundoArteFim' (TextureRect) e arraste a sua imagem para a
#     propriedade 'Texture' no Inspector!
#   - (Opcional) Você também pode arrastar a imagem para a propriedade
#     'Imagem Fundo' no nó raiz 'FimDeJogo', ou salvar como 'res://sprites/fim_fundo.png'.
# ============================================================================

@export var imagem_fundo : Texture2D = null
@export_file("*.tscn") var cena_jogar_novamente : String = "res://scenes/level_1.tscn"
@export_file("*.tscn") var cena_menu : String = "res://scenes/menu.tscn"
@export_file("*.wav", "*.mp3", "*.ogg") var musica_fim : String = "res://sounds/musica_fim_de_jogo.wav"
@export_file("*.wav", "*.mp3", "*.ogg") var som_trocar_opcao : String = "res://sounds/menu_trocar.wav"
@export_file("*.wav", "*.mp3", "*.ogg") var som_selecionar_opcao : String = "res://sounds/menu_selecionar.wav"

var suprimir_som_foco_inicial : bool = true

func _ready() -> void:
	DiretorML.tocar_musica_fim(musica_fim)
	_garantir_textura_fundo()
	
	if has_node("BotaoJogarNovamente"):
		$BotaoJogarNovamente.pressed.connect(_on_jogar_novamente_pressed)
		_conectar_sons_botao($BotaoJogarNovamente)
		$BotaoJogarNovamente.grab_focus()
	if has_node("BotaoMenu"):
		$BotaoMenu.pressed.connect(_on_menu_pressed)
		_conectar_sons_botao($BotaoMenu)
	
	get_tree().create_timer(0.05).timeout.connect(func(): suprimir_som_foco_inicial = false)

func _conectar_sons_botao(botao: Button) -> void:
	botao.focus_entered.connect(_tocar_som_trocar_opcao)
	botao.mouse_entered.connect(_tocar_som_trocar_opcao)

func _tocar_som_trocar_opcao() -> void:
	if suprimir_som_foco_inicial:
		return
	DiretorML.tocar_som(som_trocar_opcao)

func _tocar_som_selecionar_opcao() -> void:
	DiretorML.tocar_som(som_selecionar_opcao)

func _garantir_textura_fundo() -> void:
	if not has_node("FundoArteFim"):
		return
	var tex_rect : TextureRect = $FundoArteFim
	if imagem_fundo != null:
		tex_rect.texture = imagem_fundo
	if tex_rect.texture != null:
		if has_node("FundoProvisorio"):
			$FundoProvisorio.visible = false
		return
	
	var caminhos : Array[String] = [
		"res://sprites/fim_fundo.png",
		"res://scenes/fim_fundo.png",
		"res://sprites/fim_de_jogo.png",
		"res://scenes/fim_de_jogo.png"
	]
	for c in caminhos:
		if ResourceLoader.exists(c):
			var t = load(c)
			if t is Texture2D:
				tex_rect.texture = t
				if has_node("FundoProvisorio"):
					$FundoProvisorio.visible = false
				return

func _on_jogar_novamente_pressed() -> void:
	_tocar_som_selecionar_opcao()
	DiretorML.total_mortes = 0
	DiretorML.total_danos = 0
	DiretorML.poderes_usados = 0
	DiretorML.tempo_jogo = 0.0
	DiretorML.tocar_musica_fase()
	if ResourceLoader.exists(cena_jogar_novamente):
		get_tree().change_scene_to_file(cena_jogar_novamente)
	else:
		get_tree().change_scene_to_file("res://scenes/level_1.tscn")

func _on_menu_pressed() -> void:
	_tocar_som_selecionar_opcao()
	if ResourceLoader.exists(cena_menu):
		get_tree().change_scene_to_file(cena_menu)
	else:
		get_tree().change_scene_to_file("res://scenes/menu.tscn")
