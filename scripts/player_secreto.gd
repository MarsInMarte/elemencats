extends CharacterBody2D

# ============================================================================
# PLAYER EXCLUSIVO DA FASE SECRETA (player_secreto.tscn / player_secreto.gd)
# ============================================================================
# - Cena e colisor 100% independentes dos gatinhos elementais (player.tscn):
#   você pode ajustar o CollisionShape2D e o AnimatedSprite2D livremente em
#   res://scenes/player_secreto.tscn sem interferir nos gatos das Fases 1 a 4!
# - Sem poderes elementais e sem barra de cooldown: apenas movimentação, pulo,
#   sprites dos personagens secretos e entrada na caverna da Fase Secreta!
#
# ESPAÇOS DE ANIMAÇÃO NO AnimatedSprite2D (res://scenes/player_secreto.tscn):
#   - Agua  (blue_guy):   "idle_w", "walk_w", "jump_w", "die_w", "hurt_w", "enter_home_w"
#   - Terra (green_guy):  "idle_t", "walk_t", "jump_t", "die_t", "hurt_t", "enter_home_t"
#   - Fogo  (orange_guy): "idle_f", "walk_f", "jump_f", "die_f", "hurt_f", "enter_home_f"
#   - Ar    (purple_guy): "idle_a", "walk_a", "jump_a", "die_a", "hurt_a", "enter_home_a"
#   (Se deixar alguma animação vazia no editor, o script carrega automaticamente
#    os sprites padrão de res://sprites/segredo/ se existirem!)
# ============================================================================

@export_range(1, 4) var player_id : int = 1
@export_enum("Agua", "Terra", "Fogo", "Ar") var elemento : String = "Agua"
@export var speed : float = 115.0
@export var jump_velocity : float = -300.0

var estado : String = "normal"
var is_alive : bool = true
var na_casinha : bool = false
var anim_casinha_terminou : bool = true
var olhar_direcao : float = 1.0

var vida_maxima : int = 3
var vida_atual : int = 3
var timer_invulneravel : float = 0.0
var timer_anim_dano : float = 0.0

var sfx_andar : AudioStreamPlayer = null

@onready var anim : AnimatedSprite2D = $AnimatedSprite2D

func _ready() -> void:
	if DiretorML.quantidade_jogadores == 2 and player_id > 2:
		queue_free()
		return

	floor_snap_length = 4.0

	add_to_group("player")
	if has_node("Area2D"):
		$Area2D.add_to_group("player")

	vida_maxima = DiretorML.vidas_maximas_dificuldade
	vida_atual = vida_maxima

	configurar_audios()
	preencher_sprites_padrao_se_vazios()
	if anim != null:
		anim.animation_finished.connect(_on_animation_finished)

func obter_sufixo_elemento() -> String:
	match elemento:
		"Agua":
			return "w"
		"Terra":
			return "t"
		"Fogo":
			return "f"
		"Ar":
			return "a"
	return "w"

func preencher_sprites_padrao_se_vazios() -> void:
	if anim == null:
		return
	var sf : SpriteFrames = anim.sprite_frames
	if sf == null:
		sf = SpriteFrames.new()
	else:
		sf = sf.duplicate()
	anim.sprite_frames = sf

	var mapa_bichinhos : Dictionary = {
		"w": {
			"idle": "res://sprites/segredo/blue_guy/Blue_Guy_idle.png",
			"walk": "res://sprites/segredo/blue_guy/Blue_guy_walk.png",
			"die":  "res://sprites/segredo/blue_guy/Blue_Guy_die.png"
		},
		"t": {
			"idle": "res://sprites/segredo/green_guy/Green_Guy_idle.png",
			"walk": "res://sprites/segredo/green_guy/Green_guy_walk.png",
			"die":  "res://sprites/segredo/green_guy/Green_Guy_die.png"
		},
		"f": {
			"idle": "res://sprites/segredo/orange_guy/Orange_Guy_idle.png",
			"walk": "res://sprites/segredo/orange_guy/Orange_guy_walk.png",
			"die":  "res://sprites/segredo/orange_guy/Orange_Guy_die.png"
		},
		"a": {
			"idle": "res://sprites/segredo/purple_guy/Purple_guy_idle.png",
			"walk": "res://sprites/segredo/purple_guy/purple_guy_walk.png",
			"die":  "res://sprites/segredo/purple_guy/Purple_Guy_die.png"
		}
	}

	for suf in mapa_bichinhos.keys():
		var dados : Dictionary = mapa_bichinhos[suf]
		var tex_idle : Texture2D = load(dados["idle"]) if ResourceLoader.exists(dados["idle"]) else null
		var tex_walk : Texture2D = load(dados["walk"]) if ResourceLoader.exists(dados["walk"]) else null
		var tex_die  : Texture2D = load(dados["die"]) if ResourceLoader.exists(dados["die"]) else null

		_preencher_anim_se_vazia(sf, "idle_" + suf, tex_idle, 1, true, 6.0)
		_preencher_anim_se_vazia(sf, "walk_" + suf, tex_walk, 3, true, 9.0)
		_preencher_anim_se_vazia(sf, "jump_" + suf, tex_walk, 3, true, 9.0)
		_preencher_anim_se_vazia(sf, "die_" + suf, tex_die, 4, false, 8.0)
		_preencher_anim_se_vazia(sf, "hurt_" + suf, tex_die, 2, false, 8.0)
		_preencher_anim_se_vazia(sf, "machucado_" + suf, tex_die, 2, false, 8.0)

	atualizar_animacoes()

func _preencher_anim_se_vazia(sf: SpriteFrames, nome_anim: String, textura: Texture2D, qtd_frames: int, loop: bool, fps: float) -> void:
	if textura == null:
		return
	if sf.has_animation(nome_anim) and sf.get_frame_count(nome_anim) > 0:
		return
	if not sf.has_animation(nome_anim):
		sf.add_animation(nome_anim)
	sf.set_animation_loop(nome_anim, loop)
	sf.set_animation_speed(nome_anim, fps)
	for i in range(qtd_frames):
		var at := AtlasTexture.new()
		at.atlas = textura
		at.region = Rect2(i * 32, 0, 32, 32)
		sf.add_frame(nome_anim, at)

func _physics_process(delta: float) -> void:
	if not is_alive or estado == "morto":
		velocity += get_gravity() * delta
		global_position += velocity * delta
		return

	if na_casinha or estado == "casinha":
		velocity = Vector2.ZERO
		return

	if timer_invulneravel > 0.0:
		timer_invulneravel = maxf(timer_invulneravel - delta, 0.0)
	if timer_anim_dano > 0.0:
		timer_anim_dano = maxf(timer_anim_dano - delta, 0.0)

	verificar_troca_2_jogadores()

	if not is_on_floor():
		velocity += get_gravity() * delta

	if apertou_acao("jump") and is_on_floor():
		velocity.y = jump_velocity
		DiretorML.tocar_som("pular.wav")

	var direction : float = obter_eixo("left", "right")
	if direction != 0.0:
		olhar_direcao = sign(direction)
		if anim != null:
			anim.flip_h = (direction < 0.0)
		velocity.x = direction * speed
	else:
		velocity.x = move_toward(velocity.x, 0.0, speed)

	move_and_slide()
	atualizar_animacoes()
	atualizar_sons_continuos()

func verificar_troca_2_jogadores() -> void:
	if DiretorML.quantidade_jogadores != 2:
		return
	var acao_troca : String = "trocar" + str(player_id)
	if InputMap.has_action(acao_troca) and Input.is_action_just_pressed(acao_troca):
		var elemento_outro : String = ""
		for p in get_tree().get_nodes_in_group("player"):
			if p is CharacterBody2D and p != self and p.get("is_alive") == true and not p.get("na_casinha"):
				elemento_outro = String(p.get("elemento"))
				break
		var ordem : Array[String] = ["Agua", "Fogo", "Terra", "Ar"]
		var idx_atual : int = ordem.find(elemento)
		for i in range(1, ordem.size() + 1):
			var proximo : String = ordem[(idx_atual + i) % ordem.size()]
			if proximo != elemento_outro:
				elemento = proximo
				break
		atualizar_animacoes()

func atualizar_animacoes() -> void:
	if anim == null or estado == "morto" or na_casinha or estado == "casinha":
		return

	var suf : String = obter_sufixo_elemento()

	if timer_anim_dano > 0.0:
		if tem_anim("machucado_" + suf):
			tocar("machucado_" + suf)
			return
		elif tem_anim("hurt_" + suf):
			tocar("hurt_" + suf)
			return
		elif tem_anim("hurt"):
			tocar("hurt")
			return

	if not is_on_floor():
		if tem_anim("jump_" + suf):
			tocar("jump_" + suf)
		elif tem_anim("jump"):
			tocar("jump")
		elif tem_anim("walk_" + suf):
			tocar("walk_" + suf)
	elif absf(velocity.x) > 5.0:
		if tem_anim("walk_" + suf):
			tocar("walk_" + suf)
		elif tem_anim("walk"):
			tocar("walk")
	else:
		if tem_anim("idle_" + suf):
			tocar("idle_" + suf)
		elif tem_anim("idle"):
			tocar("idle")

func tem_anim(nome: String) -> bool:
	return anim != null and anim.sprite_frames != null \
		and anim.sprite_frames.has_animation(nome) \
		and anim.sprite_frames.get_frame_count(nome) > 0

func tocar(nome: String) -> void:
	if tem_anim(nome) and anim.animation != nome:
		anim.play(nome)

func entrar_na_casinha(pos_cama: Vector2) -> void:
	if na_casinha or not is_alive:
		return
	na_casinha = true
	estado = "casinha"
	velocity = Vector2.ZERO
	global_position = pos_cama + Vector2(0, 6)

	if has_node("CollisionShape2D"):
		$CollisionShape2D.set_deferred("disabled", true)
	if has_node("Area2D/CollisionShape2D"):
		$Area2D/CollisionShape2D.set_deferred("disabled", true)

	var suf : String = obter_sufixo_elemento()
	var nome_anim_casinha : String = "enter_home_" + suf
	if tem_anim(nome_anim_casinha):
		anim_casinha_terminou = false
		anim.play(nome_anim_casinha)
	elif tem_anim("enter_home"):
		anim_casinha_terminou = false
		anim.play("enter_home")
	else:
		anim_casinha_terminou = false
		if tem_anim("idle_" + suf):
			tocar("idle_" + suf)
		elif tem_anim("idle"):
			tocar("idle")
		get_tree().create_timer(0.6).timeout.connect(func(): anim_casinha_terminou = true)

func entrar_na_transicao(pos_transicao: Vector2) -> void:
	if na_casinha or not is_alive:
		return
	na_casinha = true
	estado = "casinha"
	velocity = Vector2.ZERO
	anim_casinha_terminou = false

	if has_node("CollisionShape2D"):
		$CollisionShape2D.set_deferred("disabled", true)
	if has_node("Area2D/CollisionShape2D"):
		$Area2D/CollisionShape2D.set_deferred("disabled", true)

	var suf : String = obter_sufixo_elemento()
	if tem_anim("walk_" + suf):
		tocar("walk_" + suf)
	elif tem_anim("walk"):
		tocar("walk")

	var tw := create_tween()
	tw.tween_property(self, "global_position:x", pos_transicao.x, 0.25)
	if anim != null:
		tw.parallel().tween_property(anim, "scale", Vector2(0.75, 0.75), 0.3)
	tw.parallel().tween_property(self, "modulate:a", 0.0, 0.3)
	tw.tween_callback(func():
		visible = false
		anim_casinha_terminou = true
	)

func atualizar_vidas_dificuldade(nova_vida_max: int) -> void:
	var diferenca : int = nova_vida_max - vida_maxima
	vida_maxima = nova_vida_max
	if diferenca > 0:
		vida_atual = min(vida_atual + diferenca, vida_maxima)
	else:
		vida_atual = min(vida_atual, vida_maxima)

func atualizar_energia_dificuldade(_novo_tempo_max: float) -> void:
	pass

func tomar_dano(dano: int = 1) -> void:
	if not is_alive or estado == "morto" or na_casinha or timer_invulneravel > 0.0:
		return
	vida_atual -= dano
	DiretorML.registrar_dano()
	if vida_atual <= 0:
		die()
	else:
		timer_invulneravel = 1.0
		timer_anim_dano = 0.7
		velocity.y = -135.0
		velocity.x = -olhar_direcao * 80.0
		atualizar_animacoes()

func die() -> void:
	if not is_alive or na_casinha:
		return
	is_alive = false
	estado = "morto"
	if sfx_andar != null and sfx_andar.playing:
		sfx_andar.stop()
	DiretorML.tocar_som("morrer.wav")
	DiretorML.registrar_morte()
	if has_node("CollisionShape2D"):
		$CollisionShape2D.set_deferred("disabled", true)
	if has_node("Area2D/CollisionShape2D"):
		$Area2D/CollisionShape2D.set_deferred("disabled", true)
	velocity = Vector2(0, -230.0)
	var suf : String = obter_sufixo_elemento()
	if tem_anim("die_" + suf):
		tocar("die_" + suf)
	elif tem_anim("die"):
		tocar("die")
	await get_tree().create_timer(1.25).timeout
	get_tree().reload_current_scene()

func _on_animation_finished() -> void:
	if anim == null:
		return
	var nome_a : String = String(anim.animation)
	if nome_a.begins_with("machucado_") or nome_a.begins_with("hurt"):
		timer_anim_dano = 0.0
	elif nome_a.begins_with("enter_home"):
		anim.pause()
		if anim.sprite_frames != null and anim.sprite_frames.has_animation(anim.animation):
			var qtd_f : int = anim.sprite_frames.get_frame_count(anim.animation)
			if qtd_f > 0:
				anim.frame = qtd_f - 1
		anim_casinha_terminou = true

func configurar_audios() -> void:
	DiretorML.garantir_musica_fase()
	sfx_andar = AudioStreamPlayer.new()
	sfx_andar.name = "SFX_Andar"
	sfx_andar.stream = DiretorML.carregar_som("andar.wav")
	add_child(sfx_andar)

func atualizar_sons_continuos() -> void:
	if not is_alive or estado == "morto" or na_casinha or estado == "casinha":
		if sfx_andar != null and sfx_andar.playing:
			sfx_andar.stop()
		return
	var andando_no_chao : bool = (is_on_floor() and absf(velocity.x) > 10.0 and timer_anim_dano <= 0.0)
	if sfx_andar != null and sfx_andar.stream != null:
		if andando_no_chao:
			if not sfx_andar.playing:
				sfx_andar.play()
		else:
			if sfx_andar.playing:
				sfx_andar.stop()

func apertou_acao(acao_base: String) -> bool:
	return Input.is_action_just_pressed(acao_base + str(player_id))

func obter_eixo(acao_esq: String, acao_dir: String) -> float:
	return Input.get_axis(acao_esq + str(player_id), acao_dir + str(player_id))
