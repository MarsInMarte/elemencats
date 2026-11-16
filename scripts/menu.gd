extends Control

# ============================================================================
# MENU INICIAL SIMPLES (Escolha de 2 Players ou 4 Players)
# ============================================================================
# COMO EDITAR ESTE MENU:
#   - Abra a cena 'scenes/menu.tscn' na Godot para mudar cores, fontes, textos,
#     colocar uma imagem de fundo (TextureRect) ou mudar a posição dos botões!
#   - No Inspector do nó 'Menu', você pode escolher qual fase abre ao clicar
#     nos botões mudando a propriedade 'Cena Inicial' (por padrão abre level_1.tscn).
# ============================================================================

@export_file("*.tscn") var cena_inicial : String = "res://scenes/level_1.tscn"
@export_file("*.wav", "*.mp3", "*.ogg") var musica_menu : String = "res://sounds/musica_menu.mp3"
@export_file("*.wav", "*.mp3", "*.ogg") var musica_fase : String = "res://sounds/musica_fase.wav"

func _ready() -> void:
	DiretorML.tocar_musica_menu(musica_menu)
	
	if has_node("Botao2Players"):
		$Botao2Players.pressed.connect(_on_botao_2_players_pressed)
		$Botao2Players.grab_focus() # Permite escolher direto pelo controle/teclado!
	if has_node("Botao4Players"):
		$Botao4Players.pressed.connect(_on_botao_4_players_pressed)

func _on_botao_2_players_pressed() -> void:
	DiretorML.quantidade_jogadores = 2
	iniciar_jogo()

func _on_botao_4_players_pressed() -> void:
	DiretorML.quantidade_jogadores = 4
	iniciar_jogo()

func iniciar_jogo() -> void:
	DiretorML.tocar_musica_fase(musica_fase)
	if ResourceLoader.exists(cena_inicial):
		get_tree().change_scene_to_file(cena_inicial)
	else:
		get_tree().change_scene_to_file("res://scenes/main.tscn")
