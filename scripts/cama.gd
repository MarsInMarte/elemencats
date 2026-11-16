extends Area2D

# ============================================================================
# CASINHA / CAMA INDIVIDUAL DE CADA GATINHO (cama.gd)
# ============================================================================
# COMO FUNCIONA:
#   - No Inspector, escolha 'elemento_cama': "Agua", "Terra", "Fogo" ou "Ar".
#   - Quando o gatinho do elemento certo encosta na sua casinha:
#       1. Ele entra na casinha (`entrar_na_casinha`) e toca a animação
#          "enter_home_w", "enter_home_t", "enter_home_f" ou "enter_home_a"
#          (ou você também pode colocar frames em "agua_entrando", "terra_entrando",
#          "fogo_entrando", "ar_entrando" direto no AnimatedSprite2D da casinha!).
#       2. A câmera PARA de acompanhar esse gatinho e foca nos que ainda faltam!
#       3. Quando TODOS os gatinhos da cena entram nas suas casinhas, a câmera
#          mostra TODAS as casinhas com os gatos nelas e espera a animação de
#          entrar na casinha terminar antes de ir para o próximo nível!
# ============================================================================

@export_enum("Agua", "Terra", "Fogo", "Ar") var elemento_cama : String = "Agua"
@export var level : String = ""

var ocupada : bool = false
var fase_concluida : bool = false
var anim_cama_terminou : bool = true
var gato_na_cama : CharacterBody2D = null

func _ready() -> void:
	add_to_group("camas_final")
	atualizar_sprite_cama()
	if has_node("AnimatedSprite2D"):
		$AnimatedSprite2D.animation_finished.connect(_on_anim_cama_finished)

func _physics_process(_delta: float) -> void:
	if fase_concluida or ocupada:
		return
	
	for body in get_overlapping_bodies():
		if body is CharacterBody2D and body.is_in_group("player") and body.is_alive:
			if body.elemento == elemento_cama and not body.get("na_casinha"):
				ocupada = true
				gato_na_cama = body
				print("Gatinho de ", elemento_cama, " entrou na sua casinha!")
				
				# Faz o gatinho tocar a animação de entrar na casinha e parar de ser seguido pela câmera:
				if body.has_method("entrar_na_casinha"):
					body.entrar_na_casinha(global_position)
				
				# Se você colocou animação de entrando no próprio AnimatedSprite2D da casinha, toca também:
				tocar_anim_entrando_cama()
				
				verificar_todas_as_camas()
				break

func tocar_anim_entrando_cama() -> void:
	if has_node("AnimatedSprite2D") and $AnimatedSprite2D.sprite_frames != null:
		var anim_entrando : String = elemento_cama.to_lower() + "_entrando"
		if $AnimatedSprite2D.sprite_frames.has_animation(anim_entrando) and $AnimatedSprite2D.sprite_frames.get_frame_count(anim_entrando) > 0:
			anim_cama_terminou = false
			$AnimatedSprite2D.play(anim_entrando)
			return
	anim_cama_terminou = true

func _on_anim_cama_finished() -> void:
	anim_cama_terminou = true

func verificar_todas_as_camas() -> void:
	if fase_concluida:
		return
	
	var gatinhos_na_cena : Array = []
	for p in get_tree().get_nodes_in_group("player"):
		if p is CharacterBody2D and p.is_alive:
			gatinhos_na_cena.append(p)
	
	if gatinhos_na_cena.is_empty():
		return
	
	# Verifica se TODOS os gatinhos vivos da cena já entraram na sua casinha!
	for gato in gatinhos_na_cena:
		if not gato.get("na_casinha"):
			return
	
	var camas : Array = get_tree().get_nodes_in_group("camas_final")
	for c in camas:
		c.fase_concluida = true
	
	vencer_fase()

func vencer_fase() -> void:
	print("PARABÉNS! Todos os Gatinhos entraram nas suas casinhas!")
	DiretorML.registrar_vitoria_fase()
	
	# 1. Avisa a câmera para enquadrar TODAS as casinhas e os gatos nelas!
	var cam := get_viewport().get_camera_2d()
	if cam != null and "mostrar_todas_casinhas" in cam:
		cam.mostrar_todas_casinhas = true
	
	# 2. Espera a animação do gatinho entrando na casinha terminar!
	var tempo_espera_max : float = 4.0
	var tempo_decorrido : float = 0.0
	while tempo_decorrido < tempo_espera_max:
		var todas_anim_terminaram : bool = true
		for p in get_tree().get_nodes_in_group("player"):
			if p is CharacterBody2D and p.is_alive:
				if p.get("anim_casinha_terminou") == false:
					todas_anim_terminaram = false
					break
		for c in get_tree().get_nodes_in_group("camas_final"):
			if c.get("anim_cama_terminou") == false:
				todas_anim_terminaram = false
				break
		if todas_anim_terminaram:
			break
		await get_tree().create_timer(0.1).timeout
		tempo_decorrido += 0.1
	
	# 3. Dá um tempinho com a câmera mostrando todas as casinhas e os gatos nelas antes de mudar de cena!
	await get_tree().create_timer(1.4).timeout
	
	# 4. Descobre qual é o próximo nível configurado (em qualquer uma das camas da fase)
	var proxima_fase : String = level
	if proxima_fase == "":
		for c in get_tree().get_nodes_in_group("camas_final"):
			if c.get("level") != null and c.level != "":
				proxima_fase = c.level
				break
	
	# Se estiver na level_1 e o campo 'level' estiver vazio, avança automaticamente para level_2!
	if proxima_fase == "" and get_tree().current_scene != null:
		var cena_atual_path : String = get_tree().current_scene.scene_file_path
		if cena_atual_path.ends_with("level_1.tscn") and ResourceLoader.exists("res://scenes/level_2.tscn"):
			proxima_fase = "res://scenes/level_2.tscn"
	
	if proxima_fase != "":
		get_tree().change_scene_to_file(proxima_fase)
	else:
		get_tree().reload_current_scene()

func atualizar_sprite_cama() -> void:
	if has_node("Polygon2D"):
		$Polygon2D.visible = false
	
	if has_node("AnimatedSprite2D") and $AnimatedSprite2D.sprite_frames != null:
		var nome_anim : String = elemento_cama.to_lower() # "agua", "terra", "fogo" ou "ar"
		if $AnimatedSprite2D.sprite_frames.has_animation(nome_anim):
			$AnimatedSprite2D.play(nome_anim)
