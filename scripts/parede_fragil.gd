extends StaticBody2D

# ============================================================================
# PAREDE, CHÃO E PAREDE REFORÇADA (COMBOS ELEMENTAIS!)
# ============================================================================
# IMPORTANTE:
#   - Nenhuma cor (modulate) ou tamanho (scale) é alterado por código!
#
# ESPAÇOS DE ANIMAÇÃO NO AnimatedSprite2D:
#   1. PAREDE NORMAL (material_resistente = false):
#        * Parada:          "parede"
#        * Molhando:        "parede molhando" (ou "molhada")
#        * Quebrando:       "parede quebrando" (ou "quebrando")
#        * Quebrada (opc.): "parede quebrada"
#
#   2. PAREDE REFORÇADA / RESISTENTE (material_resistente = true -> Combo Ar + Terra):
#        * Parada:          "parede reforcada" (ou "Parede_quebravel")
#        * Quebrando:       "parede reforcada quebrando"
#        * Quebrada (opc.): "parede reforcada quebrada"
#      (Quando quebrada, ela toca a animação quebrando, fica parada quebrada por
#       'tempo_quebrada_antes_de_sumir' segundos e depois some!)
# ============================================================================

@export var material_resistente : bool = false # Se true: Parede Reforçada (SÓ quebra com o Combo Ar + Terra!)
@export var precisa_molhar : bool = true       # Para chão/parede normal e fogueira: Água sempre molha antes!
@export var vira_fogueira_luz : bool = false   # Se true: Água molha -> Terra racha -> Fogo acende!
@export var queima_com_fogo : bool = false     # Se true: Gato de Fogo transformado em fogo destrói esta parede!

# Se false (padrão): a parede quebra, perde a colisão e FICA LÁ quebrada no cenário sem sumir!
# Se true: ela fica quebrada por 'tempo_quebrada_antes_de_sumir' segundos e depois some.
@export var sumir_depois_de_quebrar : bool = false
@export var tempo_quebrada_antes_de_sumir : float = 1.5

var encharcada : bool = false
var rachado : bool = false
var aceso : bool = false
var quebrando : bool = false
var life : int = 1

func _ready() -> void:
	if has_node("Area2D"):
		$Area2D.area_entered.connect(_on_area_2d_area_entered)
		$Area2D.body_entered.connect(_on_area_2d_body_entered)
	
	# Se for Parede Reforçada (material_resistente = true), já inicia no visual reforçado!
	if material_resistente:
		tocar_anim_se_existir("reforcada_parada")
	else:
		tocar_anim_se_existir("normal_parada")

func _physics_process(_delta: float) -> void:
	if quebrando:
		return
	
	if has_node("Area2D"):
		for area in $Area2D.get_overlapping_areas():
			processar_contato(area)
		for body in $Area2D.get_overlapping_bodies():
			if body is CharacterBody2D and body.is_in_group("player"):
				processar_jogador(body)
	
	# Também verifica proximidade direta com a parede (caso a colisão física pare o gato na borda)
	var area_parede := pegar_area_global().grow(14.0)
	for p in get_tree().get_nodes_in_group("player"):
		if p is CharacterBody2D and p.get("is_alive") == true:
			var retangulo_gato := Rect2(p.global_position + Vector2(-15, -26), Vector2(30, 28))
			if area_parede.intersects(retangulo_gato):
				processar_jogador(p)

func _on_area_2d_area_entered(area: Area2D) -> void:
	if not quebrando:
		processar_contato(area)

func _on_area_2d_body_entered(body: Node) -> void:
	if not quebrando and body is CharacterBody2D and body.is_in_group("player"):
		processar_jogador(body)

func processar_contato(area: Area2D) -> void:
	if quebrando:
		return
	var dono = area.get_parent()
	if dono is CharacterBody2D and dono.is_in_group("player"):
		processar_jogador(dono)
	elif area.is_in_group("bola_fogo"):
		if queima_com_fogo:
			quebrar_objeto()
		else:
			acender_fogueira()

func processar_jogador(jogador: CharacterBody2D) -> void:
	if quebrando:
		return

	# SE ESTA PAREDE FOR QUEIMÁVEL PELO GATO DE FOGO:
	if queima_com_fogo and jogador.elemento == "Fogo" and jogador.estado == "fogo":
		if not ("fase_fogo" in jogador) or jogador.fase_fogo == "queimando":
			quebrar_objeto()
			return

	# PASSO 1: GATO DE ÁGUA EM FORMA LÍQUIDA ("poca") -> Molha o chão ou a parede!
	if not material_resistente and jogador.elemento == "Agua" and jogador.estado == "poca" and not encharcada:
		encharcada = true
		tocar_anim_se_existir("molhada")
		print("Gato de Água molhou o chão/parede! Agora o Gato de Terra pode agir!")

	# PASSO 2: GATO DE TERRA EM FORMA DE BOLA DE PEDRA ("bola")
	if jogador.elemento == "Terra" and jogador.estado == "bola":
		if "fase_pedra" in jogador and jogador.fase_pedra != "rolando":
			return
		
		# CASO A: PAREDE OU CHÃO REFORÇADO (material_resistente = true) -> SÓ QUEBRA COM O COMBO AR + TERRA!
		if material_resistente:
			var com_super_impulso_ar : bool = ("timer_mola_ar" in jogador) and jogador.timer_mola_ar > 0.0
			if com_super_impulso_ar:
				print("COMBO AR + TERRA! A parede/chão reforçado foi destruído pelo impacto!")
				quebrar_objeto()
			return
		
		# CASO B: CHÃO OU PAREDE NORMAL -> Água SEMPRE tem que molhar antes!
		if precisa_molhar and not encharcada:
			return
			
		if vira_fogueira_luz:
			if not rachado:
				rachado = true
				tocar_anim_se_existir("rachada")
				print("Gato de Terra rachou o chão úmido! Agora o Gato de Fogo pode virar fogo e acender!")
		else:
			quebrar_objeto()

	# PASSO 3: GATO DE FOGO TRANSFORMADO EM FOGO ("fogo") -> Acende o chão rachado!
	if jogador.elemento == "Fogo" and jogador.estado == "fogo":
		if not ("fase_fogo" in jogador) or jogador.fase_fogo == "queimando":
			acender_fogueira()


# ============================================================================
# QUEBRAR PAREDE NORMAL OU PAREDE REFORÇADA:
#   1. Desativa a colisão para liberar a passagem.
#   2. Toca a animação de quebrar ("parede reforcada quebrando" se for reforçada,
#      ou "parede quebrando" se for normal) e para no último frame quebrado!
#   3. Fica lá no cenário sem colisão (ou some se 'sumir_depois_de_quebrar = true')!
# ============================================================================
func quebrar_objeto() -> void:
	if quebrando:
		return
	life -= 1
	if life > 0:
		return
	
	quebrando = true
	if queima_com_fogo:
		DiretorML.tocar_som("queimar.wav")
	else:
		DiretorML.tocar_som("bola_terra.wav")
	
	# Desativa todas as colisões para que os gatinhos já possam atravessar livremente!
	for c in find_children("*", "CollisionShape2D", true, false):
		c.set_deferred("disabled", true)
	for c in find_children("*", "CollisionPolygon2D", true, false):
		c.set_deferred("disabled", true)
	
	# 1. Toca a animação da parede quebrando e espera ela chegar ao último frame!
	await _tocar_animacao_quebrando()
	
	# 2. Se houver uma animação específica de parede quebrada (parada no chão), toca ela;
	#    caso contrário, ela permanece parada no último frame da animação quebrando!
	tocar_anim_se_existir("quebrada")
	
	# 3. Por padrão (sumir_depois_de_quebrar = false), a parede quebrada FICA LÁ no cenário sem colisão!
	if sumir_depois_de_quebrar:
		await get_tree().create_timer(tempo_quebrada_antes_de_sumir).timeout
		visible = false
		queue_free()

func _tocar_animacao_quebrando() -> bool:
	var sprites : Array[AnimatedSprite2D] = _obter_animated_sprites()
	if sprites.is_empty():
		return false
	
	var anim_principal : AnimatedSprite2D = sprites[0]
	var sf : SpriteFrames = anim_principal.sprite_frames
	if sf == null:
		return false
	
	var nome_escolhido : String = _achar_nome_anim(sf, "quebrando")
	if nome_escolhido == "":
		return false
	
	for sp in sprites:
		if sp.sprite_frames != null and sp.sprite_frames.has_animation(nome_escolhido):
			sp.play(nome_escolhido)
	
	var qtd_frames : int = sf.get_frame_count(nome_escolhido)
	var fps : float = maxf(sf.get_animation_speed(nome_escolhido), 1.0)
	var tem_loop : bool = sf.get_animation_loop(nome_escolhido)
	
	if qtd_frames > 1:
		if not tem_loop:
			await anim_principal.animation_finished
		else:
			var duracao : float = float(qtd_frames) / fps
			await get_tree().create_timer(duracao).timeout
			for sp in sprites:
				sp.pause()
				sp.frame = qtd_frames - 1
	
	return true

func acender_fogueira() -> void:
	if vira_fogueira_luz and rachado and not aceso:
		aceso = true
		DiretorML.tocar_som("queimar.wav")
		tocar_anim_se_existir("acesa")
		print("Combo Água + Terra + Fogo completo! O chão rachado foi aceso pelo Gato de Fogo!")

func _obter_animated_sprites() -> Array[AnimatedSprite2D]:
	var lista : Array[AnimatedSprite2D] = []
	for child in find_children("*", "AnimatedSprite2D", true, false):
		if child is AnimatedSprite2D:
			lista.append(child)
	return lista

func _achar_nome_anim(sf: SpriteFrames, tipo: String) -> String:
	if sf == null:
		return ""
	
	if sf.has_animation(tipo) and sf.get_frame_count(tipo) > 0:
		return tipo
	
	# 1. Animação inicial da Parede Reforçada (parada)
	if tipo == "reforcada_parada":
		var candidatos_ref : Array[String] = [
			"parede reforcada", "parede_reforcada", "Parede_quebravel", "parede_quebravel", "reforcada"
		]
		for c in candidatos_ref:
			if sf.has_animation(c) and sf.get_frame_count(c) > 0:
				return c
		return ""
	
	# 2. Animação inicial da Parede Normal (parada)
	elif tipo == "normal_parada":
		if sf.has_animation("parede") and sf.get_frame_count("parede") > 0:
			return "parede"
		return ""
	
	# 3. Animação da Parede Normal molhando
	elif tipo == "molhada":
		var candidatos_molhada : Array[String] = [
			"parede molhando", "molhando", "parede_molhando",
			"parede_molhada", "parede molhada"
		]
		for c in candidatos_molhada:
			if sf.has_animation(c) and sf.get_frame_count(c) > 0:
				return c
		for anim_nome in sf.get_animation_names():
			if String(anim_nome).to_lower().find("molha") != -1 and sf.get_frame_count(anim_nome) > 0:
				return String(anim_nome)
	
	# 4. Animação Quebrando (diferencia Parede Reforçada de Parede Normal!)
	elif tipo == "quebrando":
		if material_resistente:
			var candidatos_ref_quebrando : Array[String] = [
				"parede reforcada quebrando", "parede_reforcada_quebrando",
				"reforcada quebrando", "reforcada_quebrando",
				"Parede_quebravel", "parede_quebravel"
			]
			for c in candidatos_ref_quebrando:
				if sf.has_animation(c) and sf.get_frame_count(c) > 0:
					return c
		
		var candidatos_quebrando : Array[String] = [
			"parede quebrando", "parede_quebrando", "quebrando",
			"Parede_quebravel", "parede_quebravel", "parede porrada", "parede_porrada"
		]
		for c in candidatos_quebrando:
			if sf.has_animation(c) and sf.get_frame_count(c) > 0:
				return c
		for anim_nome in sf.get_animation_names():
			var lower := String(anim_nome).to_lower()
			if (lower.find("quebra") != -1 or lower.find("porrada") != -1) and sf.get_frame_count(anim_nome) > 0:
				return String(anim_nome)
	
	# 5. Animação Quebrada (parada no chão após quebrar)
	elif tipo == "quebrada":
		if material_resistente:
			var candidatos_ref_quebrada : Array[String] = [
				"parede reforcada quebrada", "parede_reforcada_quebrada",
				"reforcada quebrada", "reforcada_quebrada"
			]
			for c in candidatos_ref_quebrada:
				if sf.has_animation(c) and sf.get_frame_count(c) > 0:
					return c
		
		var candidatos_quebrada : Array[String] = [
			"parede quebrada", "parede_quebrada", "quebrada"
		]
		for c in candidatos_quebrada:
			if sf.has_animation(c) and sf.get_frame_count(c) > 0:
				return c
	
	return ""

func tocar_anim_se_existir(tipo: String) -> void:
	var sprites : Array[AnimatedSprite2D] = _obter_animated_sprites()
	for sp in sprites:
		var nome_real : String = _achar_nome_anim(sp.sprite_frames, tipo)
		if nome_real != "":
			sp.play(nome_real)

func pegar_area_global() -> Rect2:
	var area := Rect2()
	var primeira := true
	for c in find_children("*", "CollisionShape2D", true, false):
		if c.shape == null or c.disabled:
			continue
		var r : Rect2 = c.global_transform * c.shape.get_rect()
		area = r if primeira else area.merge(r)
		primeira = false
	if has_node("AnimatedSprite2D") and $AnimatedSprite2D.sprite_frames != null:
		var anim_node : AnimatedSprite2D = $AnimatedSprite2D
		var nome_atual : String = anim_node.animation
		if anim_node.sprite_frames.has_animation(nome_atual) and anim_node.sprite_frames.get_frame_count(nome_atual) > 0:
			var tex : Texture2D = anim_node.sprite_frames.get_frame_texture(nome_atual, 0)
			if tex != null:
				var tam : Vector2 = tex.get_size() * anim_node.global_scale.abs()
				var r_anim := Rect2(anim_node.global_position - tam * 0.5, tam)
				area = r_anim if primeira else area.merge(r_anim)
				primeira = false
	if primeira:
		area = Rect2(global_position - Vector2(16, 32), Vector2(32, 64))
	return area
