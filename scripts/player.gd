extends CharacterBody2D

# ============================================================================
# SCRIPT UNIFICADO DOS 4 GATINHOS ELEMENTAIS (Água, Terra, Fogo e Ar)
# ============================================================================
# IMPORTANTE:
#   - Nenhuma cor (modulate) ou tamanho (scale) é alterado via código!
#   - Todas as mudanças visuais dos personagens vêm 100% do AnimatedSprite2D!
#
# ONDE COLOCAR OS SPRITES NO PLAYER.TSCN (AnimatedSprite2D -> SpriteFrames):
#   - Agua:  idle_w, walk_w, jump_w, hurt_w, die_w, poca_w, gelo_w, vapor_w,
#            unpoca_w, ungelo_w, unvapor_w, enter_home_w
#   - Terra: idle_t, walk_t, jump_t, hurt_t, die_t, turning_stone, stone,
#            unstone_t, enter_home_t
#   - Fogo:  idle_f, walk_f, jump_f, hurt_f, die_f, turning_fire_f, fire_f,
#            unfire_f, enter_home_f
#   - Ar:    idle_a, walk_a, jump_a, hurt_a, die_a, dash, glide_a,
#            button_a (apertando botão!), enter_home_a
# ============================================================================

@export var player_id : int = 1
@export_enum("Agua", "Terra", "Fogo", "Ar") var elemento : String = "Agua"

const SPEED_NORMAL = 140.0
const SPEED_FOGO   = 165.0
const SPEED_GELO   = 210.0
const SPEED_BOLA   = 260.0
const JUMP_VELOCITY = -270.0

# --- CENAS DE PREFABS (Bola de Ar e Rastro de Chão de Gelo) ---
const CENA_BOLA_AR = preload("res://scenes/bola_ar.tscn")
const CENA_RASTRO_GELO = preload("res://prefabs/rastro_gelo.tscn")
const TIRO_CUSTO = 1.0
var tempo_tiro : float = 0.0

# --- CONFIGURAÇÕES DO GATINHO DE AR ---
const AR_PULOS_EXTRAS = 1          # 1 = Pulo Duplo (Double Jump)
const AR_DASH_SPEED = 360.0
const AR_DASH_DURACAO = 0.18
const AR_DASH_CUSTO = 1.0
const AR_QUEDA_PLANANDO = 45.0
var pulos_extras : int = 0
var dash_disponivel : bool = true
var dash_timer : float = 0.0
var dash_direcao : float = 1.0

# --- CONFIGURAÇÕES DE VIDA, DANO E MORTE (3 danos = morre no nível Normal!) ---
var vida_maxima : int = 3
var vida_atual : int = 3
var is_alive : bool = true
var timer_invulneravel : float = 0.0
var timer_anim_dano : float = 0.0
@export var limite_queda : float = 350.0 # Y abaixo do qual o gatinho morre
var olhar_direcao : float = 1.0          # 1 = direita, -1 = esquerda

# Estados possíveis por elemento:
#   - Agua:  "normal", "poca", "gelo", "vapor"
#   - Terra: "normal", "bola"
#   - Fogo:  "normal", "fogo"
#   - Ar:    "normal", "planando", "dash"
#   - Todos: "casinha", "morto"
var estado : String = "normal"

# Guarda qual animação inversa ("desvirar") está tocando no momento ("" = nenhuma)
var anim_desvirando : String = ""

# Animação exclusiva do Gato de Ar quando aperta um botão ("button_a")
var tocando_anim_botao_ar : bool = false

# Controle de quando o gatinho entrou na sua casinha no fim da fase
var na_casinha : bool = false
var anim_casinha_terminou : bool = false

# Se pisar no rastro congelado onde o Cubo de Gelo passou, fica true
var no_chao_escorregadio : bool = false

# --- VARIÁVEIS DE TEMPO E COOLDOWN (em segundos) ---
var tempo_maximo : float = 5.0
var tempo_atual : float = 5.0
var recarregando : bool = false

# Referências visuais da Barra de Cooldown acima do gatinho (só aparece quando usada!)
var barra_container : Node2D = null
var barra_fundo : Polygon2D = null
var barra_preenchimento : Polygon2D = null

# --- CONTROLE DE FASE DAS TRANSFORMAÇÕES (O cooldown SÓ começa após a animação terminar!) ---
# Água / Gelo / Fumaça (Vapor): "" = normal | "virando" = tocando animação | "ativo" = transformação concluída
var fase_agua : String = ""

# Terra (Bola de Pedra): "" = normal | "virando" = tocando turning_stone | "rolando" = já virou bola
var fase_pedra : String = ""
var timer_mola_ar : float = 0.0

# Fogo (Transformação em Fogo): "" = normal | "virando" = tocando turning_fire_f | "queimando" = já virou fire_f
var fase_fogo : String = ""

# --- PLAYERS DE ÁUDIO CONTÍNUOS (Andar e Flutuar) ---
var sfx_andar : AudioStreamPlayer = null
var sfx_flutuar : AudioStreamPlayer = null

@onready var anim : AnimatedSprite2D = $AnimatedSprite2D

func _ready() -> void:
	# SE ESTIVER NO MODO 2 PLAYERS: Deixa APENAS 2 gatos na tela (player_id 1 e 2) e remove o 3 e o 4!
	if DiretorML.quantidade_jogadores == 2 and player_id > 2:
		queue_free()
		return

	# Evita que o gatinho perca contato com o chão por 1 frame ao correr entre tiles do TileMapLayer!
	floor_snap_length = 4.0

	add_to_group("player")
	if has_node("Area2D"):
		$Area2D.add_to_group("player")
		$Area2D.area_entered.connect(_on_area_2d_area_entered)
		$Area2D.body_entered.connect(_on_area_2d_body_entered)
	
	vida_maxima = DiretorML.vidas_maximas_dificuldade
	vida_atual = vida_maxima
	
	criar_barra_cooldown()
	configurar_audios()
	anim.animation_finished.connect(_on_animation_finished)


func _physics_process(delta: float) -> void:
	# 0. SE ESTIVER MORTO: Faz o saltinho estilo Super Mario e cai para fora da tela!
	if not is_alive or estado == "morto":
		velocity += get_gravity() * delta
		global_position += velocity * delta
		return

	# 0.5 SE JÁ ENTROU NA CASINHA: Fica paradinho na casinha esperando os amigos!
	if na_casinha or estado == "casinha":
		velocity.x = 0.0
		if not is_on_floor():
			velocity += get_gravity() * delta
		else:
			velocity.y = 0.0
		move_and_slide()
		if barra_container != null:
			barra_container.visible = false
		atualizar_sons_continuos()
		return

	# Verifica tecla de mudança de elemento quando estiver no modo 2 Players
	verificar_troca_2_jogadores()

	if tempo_tiro > 0:
		tempo_tiro -= delta
	if timer_mola_ar > 0:
		timer_mola_ar -= delta
	if timer_invulneravel > 0:
		timer_invulneravel -= delta
	if timer_anim_dano > 0:
		timer_anim_dano -= delta

	# 1. GRAVIDADE
	if estado == "vapor":
		velocity.y = -35.0
	elif estado == "bola" and not is_on_floor():
		velocity += get_gravity() * 1.25 * delta
	elif estado != "dash" and not is_on_floor():
		velocity += get_gravity() * delta

	# 2. PODERES DE CADA ELEMENTO
	if elemento == "Agua":
		poderes_agua(delta)
	elif elemento == "Terra":
		poderes_terra(delta)
	elif elemento == "Fogo":
		poderes_fogo(delta)
	elif elemento == "Ar":
		poderes_ar(delta)

	# Atualiza a barra visual de Cooldown (só aparece quando o poder já transformou e está gastando/recarregando!)
	atualizar_barra_cooldown()

	# MORTE POR QUEDA
	if global_position.y > limite_queda:
		die()
		return

	no_chao_escorregadio = is_on_floor() and esta_no_gelo()

	# 3. PULO (Pular ou Planar com o botão de pulo NUNCA ativa nem gasta a barra de cooldown!)
	if apertou_acao("jump"):
		if is_on_floor():
			if estado == "normal" or (estado == "fogo" and fase_fogo == "queimando"):
				velocity.y = JUMP_VELOCITY
				tocar_som("pular.wav")
			elif estado == "bola" and fase_pedra != "virando":
				velocity.y = JUMP_VELOCITY * 0.78
				tocar_som("pular.wav")
			elif estado == "gelo" and fase_agua == "ativo":
				velocity.y = JUMP_VELOCITY * 0.75
				tocar_som("pular.wav")
		# DOUBLE JUMP DO GATINHO DE AR:
		elif elemento == "Ar" and (estado == "normal" or estado == "planando") and pulos_extras > 0:
			pulos_extras -= 1
			estado = "normal"
			velocity.y = JUMP_VELOCITY * 0.9
			tocar_som("pulo_duplo.wav")

	# Pancada para baixo no ar na forma de Bola de Pedra:
	if estado == "bola" and not is_on_floor() and apertou_acao("down"):
		velocity.y = 320.0

	# 4. MOVIMENTAÇÃO POR ESTADO
	var direction := obter_eixo("left", "right")
	
	if direction > 0:
		olhar_direcao = 1.0
		anim.flip_h = false
	elif direction < 0:
		olhar_direcao = -1.0
		anim.flip_h = true

	if estado == "dash":
		pass

	elif estado == "gelo":
		if fase_agua == "virando":
			velocity.x = move_toward(velocity.x, 0, 5.0)
		else:
			if direction != 0:
				velocity.x = move_toward(velocity.x, direction * SPEED_GELO, 5.0)
			else:
				velocity.x = move_toward(velocity.x, 0, 1.5)
			
			if abs(velocity.x) > 10.0 and is_on_floor():
				criar_rastro_gelo()

	elif estado == "poca":
		if fase_agua == "virando":
			velocity.x = 0
		else:
			if direction != 0:
				velocity.x = direction * SPEED_NORMAL
			else:
				velocity.x = move_toward(velocity.x, 0, SPEED_NORMAL)

	elif estado == "bola":
		if fase_pedra == "virando":
			velocity.x = 0
		elif timer_mola_ar > 0:
			if direction != 0:
				velocity.x = move_toward(velocity.x, direction * SPEED_BOLA, 8.0)
		else:
			if direction != 0:
				velocity.x = direction * SPEED_BOLA
			else:
				velocity.x = move_toward(velocity.x, 0, SPEED_BOLA)

	elif estado == "fogo":
		# Enquanto está na animação de se tornar fogo ("virando"), aguarda terminar!
		if fase_fogo == "virando":
			velocity.x = 0
		else:
			if direction != 0:
				velocity.x = direction * SPEED_FOGO
			else:
				velocity.x = move_toward(velocity.x, 0, SPEED_FOGO)

	else:
		if no_chao_escorregadio:
			if direction != 0:
				velocity.x = move_toward(velocity.x, direction * SPEED_GELO, 5.0)
			else:
				velocity.x = move_toward(velocity.x, 0, 1.8)
		else:
			if direction != 0:
				velocity.x = direction * SPEED_NORMAL
			else:
				velocity.x = move_toward(velocity.x, 0, SPEED_NORMAL)

	move_and_slide()
	
	# Se o Gato de Fogo já está em fogo ("queimando"), queima paredes/obstáculos encostados!
	if elemento == "Fogo" and estado == "fogo" and fase_fogo == "queimando":
		queimar_objetos_encostados()
	
	# 5. ANIMAÇÕES E ÁUDIOS CONTÍNUOS
	atualizar_animacoes()
	atualizar_sons_continuos()


# ============================================================================
# 1. PODERES DO GATINHO DE ÁGUA (power1)
#    O cooldown SÓ começa depois que a animação de transformação
#    ("poca_w", "gelo_w" ou "vapor_w") terminar!
# ============================================================================
func poderes_agua(delta: float) -> void:
	if gerenciar_recarga(delta):
		return

	if estado == "gelo" or estado == "vapor":
		if apertou_acao("power"):
			voltar_normal()
			return
		# Só gasta o tempo/cooldown DEPOIS que a animação gelo_w / vapor_w terminou ("ativo")!
		if fase_agua == "ativo":
			tempo_atual -= delta * 0.5
			if tempo_atual <= 0:
				forcar_volta_normal()
		return

	if apertou_acao("power"):
		if estado == "poca":
			voltar_normal()
		else:
			DiretorML.registrar_poder()
			anim_desvirando = ""
			estado = "poca"
			iniciar_fase_transformacao_agua("poca_w")
			tocar_som("poca.wav")

	# Só gasta o tempo/cooldown DEPOIS que a animação poca_w terminou ("ativo")!
	if estado == "poca" and fase_agua == "ativo":
		tempo_atual -= delta * 0.8
		if tempo_atual <= 0:
			forcar_volta_normal()

	recuperar_tempo_normal(delta)

func iniciar_fase_transformacao_agua(nome_anim: String) -> void:
	if tem_anim(nome_anim) and not anim.sprite_frames.get_animation_loop(nome_anim):
		fase_agua = "virando"
		anim.play(nome_anim)
	else:
		fase_agua = "ativo"

func virar_gelo() -> void:
	if elemento != "Agua":
		return
	DiretorML.registrar_poder()
	anim_desvirando = ""
	estado = "gelo"
	tempo_atual = tempo_maximo
	iniciar_fase_transformacao_agua("gelo_w")
	tocar_som("gelo.wav")
	print("Combo Água + Ar! O Gatinho de Água virou um Cubo de Gelo!")

func virar_vapor() -> void:
	if elemento != "Agua":
		return
	DiretorML.registrar_poder()
	anim_desvirando = ""
	estado = "vapor"
	tempo_atual = tempo_maximo
	iniciar_fase_transformacao_agua("vapor_w")
	tocar_som("flutuar.wav")
	print("Combo Água + Fogo! O Gatinho de Água virou uma Nuvem de Vapor!")


# ============================================================================
# 2. PODERES DO GATINHO DE TERRA (power2)
#    O cooldown SÓ começa depois que a animação "turning_stone" terminar!
# ============================================================================
func poderes_terra(delta: float) -> void:
	if gerenciar_recarga(delta):
		return

	if apertou_acao("power"):
		if estado == "bola":
			voltar_normal()
		else:
			DiretorML.registrar_poder()
			anim_desvirando = ""
			estado = "bola"
			if tem_anim("turning_stone") and not anim.sprite_frames.get_animation_loop("turning_stone"):
				fase_pedra = "virando"
				anim.play("turning_stone")
			else:
				fase_pedra = "rolando"
			velocity = Vector2.ZERO
			tocar_som("bola_terra.wav")
			if has_node("Area2D"):
				$Area2D.add_to_group("ataque_terra")

	# O cooldown/tempo só gasta DEPOIS que a animação turning_stone terminou ("rolando")!
	if estado == "bola" and fase_pedra == "rolando":
		if velocity.length() > 5.0:
			tempo_atual -= delta * 2.4
		else:
			tempo_atual -= delta * 1.2
		if tempo_atual <= 0:
			forcar_volta_normal()

	recuperar_tempo_normal(delta)

func impulso_mola_ar(direcao_vento: Vector2) -> void:
	if elemento != "Terra" or estado != "bola":
		return
	DiretorML.registrar_poder()
	fase_pedra = "rolando"
	timer_mola_ar = 2.0
	velocity.y = JUMP_VELOCITY * 1.38
	velocity.x = direcao_vento.x * 200.0
	tocar_som("bola_terra.wav")
	print("Combo Ar + Terra! Super Pulo ativado — agora pode quebrar chãos e paredes resistentes!")


# ============================================================================
# 3. PODERES DO GATINHO DE FOGO (power3)
#    O cooldown SÓ começa depois que a animação "turning_fire_f" terminar!
# ============================================================================
func poderes_fogo(delta: float) -> void:
	if gerenciar_recarga(delta):
		return

	if apertou_acao("power"):
		if estado == "fogo":
			voltar_normal()
		else:
			DiretorML.registrar_poder()
			anim_desvirando = ""
			estado = "fogo"
			tocar_som("bola_fogo.wav")
			# Primeiro toca a animação se tornando fogo ("turning_fire_f"):
			if tem_anim("turning_fire_f") and not anim.sprite_frames.get_animation_loop("turning_fire_f"):
				fase_fogo = "virando"
				velocity.x = 0
				anim.play("turning_fire_f")
			else:
				fase_fogo = "queimando"
				tocar_som("queimar.wav")
			
			if has_node("Area2D"):
				$Area2D.add_to_group("bola_fogo")
				$Area2D.add_to_group("ataque_fogo")

	# O tempo/cooldown SÓ gasta depois que a animação "turning_fire_f" terminou e já está em "fire_f"!
	if estado == "fogo" and fase_fogo == "queimando":
		tempo_atual -= delta * 0.9
		if tempo_atual <= 0:
			forcar_volta_normal()

	recuperar_tempo_normal(delta)

# Garante que o Gato de Fogo (já em "fire_f") queime paredes/obstáculos ao encostar neles!
func queimar_objetos_encostados() -> void:
	for i in get_slide_collision_count():
		var col = get_slide_collision(i).get_collider()
		if col != null:
			if col.has_method("queimar"):
				col.queimar(false, 1)
			elif col.has_method("acender_fogueira"):
				col.acender_fogueira()
			elif "queima_com_fogo" in col and col.queima_com_fogo and col.has_method("quebrar_objeto"):
				col.quebrar_objeto()
	
	if has_node("Area2D"):
		for body in $Area2D.get_overlapping_bodies():
			if body != self:
				if body.has_method("queimar"):
					body.queimar(false, 1)
				elif body.has_method("acender_fogueira"):
					body.acender_fogueira()
				elif "queima_com_fogo" in body and body.queima_com_fogo and body.has_method("quebrar_objeto"):
					body.quebrar_objeto()
				elif body is CharacterBody2D and body.is_in_group("player"):
					verificar_combo_contato(body)

func _on_area_2d_area_entered(area: Area2D) -> void:
	var outro = area.get_parent()
	if outro is CharacterBody2D and outro != self and outro.is_in_group("player"):
		verificar_combo_contato(outro)

func _on_area_2d_body_entered(body: Node) -> void:
	if body is CharacterBody2D and body != self and body.is_in_group("player"):
		verificar_combo_contato(body)
	elif elemento == "Fogo" and estado == "fogo" and fase_fogo == "queimando":
		if body.has_method("queimar"):
			body.queimar(false, 1)
		elif body.has_method("acender_fogueira"):
			body.acender_fogueira()

func verificar_combo_contato(outro: CharacterBody2D) -> void:
	if elemento == "Fogo" and estado == "fogo" and fase_fogo == "queimando" and outro.elemento == "Agua":
		if outro.estado == "poca":
			outro.virar_vapor()
		elif outro.estado == "gelo":
			outro.estado = "poca"
			outro.iniciar_fase_transformacao_agua("poca_w")
			tocar_som("poca.wav")


# ============================================================================
# 4. PODERES DO GATINHO DE AR (power4)
#    Pular / planar segurando jump NUNCA ativa a barra de cooldown!
#    Apenas o botão de poder (Bola de Ar no chão ou Dash no ar) usa cooldown!
# ============================================================================
func poderes_ar(delta: float) -> void:
	if is_on_floor():
		pulos_extras = AR_PULOS_EXTRAS
		dash_disponivel = true
		if estado == "planando":
			voltar_normal()

	# 1. DASH EM ANDAMENTO
	if estado == "dash":
		dash_timer -= delta
		velocity = Vector2(dash_direcao * AR_DASH_SPEED, 0)
		if dash_timer <= 0 or is_on_wall():
			voltar_normal()
			velocity.x = dash_direcao * SPEED_NORMAL
			if tempo_atual <= 0:
				tempo_atual = 0
				forcar_volta_normal()
		return

	if gerenciar_recarga(delta):
		if estado == "planando":
			voltar_normal()
		return

	# 2. PLANAGEM NO AR (Segurar pulo faz planar suavemente, SEM gastar cooldown de poder!)
	var segurando_pulo := segurando_acao("jump")
	if not is_on_floor() and velocity.y > 0 and segurando_pulo:
		if estado != "planando":
			estado = "planando"
		velocity.y = min(velocity.y, AR_QUEDA_PLANANDO)
	elif estado == "planando" and (is_on_floor() or not segurando_pulo):
		voltar_normal()

	# 3. BOTÃO DE PODER (power4):
	#    - NO CHÃO -> Lança a Bola de Ar!
	#    - NO AR / PLANANDO -> Dá o DASH!
	if apertou_acao("power"):
		if is_on_floor():
			if tempo_tiro <= 0:
				DiretorML.registrar_poder()
				var mira_ar := obter_direcao_mira()
				lancar_bola_direcional(CENA_BOLA_AR, mira_ar)
				tocar_som("dash.wav")
				return
		else:
			if dash_disponivel and estado != "dash":
				DiretorML.registrar_poder()
				var dir_input := obter_eixo("left", "right")
				dash_direcao = sign(dir_input) if dir_input != 0 else olhar_direcao
				estado = "dash"
				dash_disponivel = false
				dash_timer = AR_DASH_DURACAO
				tempo_atual -= AR_DASH_CUSTO
				velocity = Vector2(dash_direcao * AR_DASH_SPEED, 0)
				tocar_som("dash.wav")
				return

	if estado == "normal" or estado == "planando":
		recuperar_tempo_normal(delta)


# ============================================================================
# MIRA E LANÇAMENTO DA BOLA DE AR
# ============================================================================
func obter_direcao_mira() -> Vector2:
	var mira := Vector2(
		obter_eixo("left", "right"),
		obter_eixo("jump", "down")
	)
	if mira == Vector2.ZERO:
		mira = Vector2(olhar_direcao, 0.0)
	return mira.normalized()

func lancar_bola_direcional(cena_bola: PackedScene, dir_vetor: Vector2, custo: float = TIRO_CUSTO) -> void:
	var bola = cena_bola.instantiate()
	bola.direcao_vetor = dir_vetor
	bola.direcao = sign(dir_vetor.x) if dir_vetor.x != 0 else olhar_direcao
	bola.dono = self
	get_parent().add_child(bola)
	bola.global_position = global_position + Vector2(0, -12) + dir_vetor * 14.0
	
	tempo_tiro = bola.attack_speed if "attack_speed" in bola else 0.35
	
	tempo_atual -= custo
	if tempo_atual <= 0:
		tempo_atual = 0
		forcar_volta_normal()


# ============================================================================
# BARRA DE COOLDOWN VISÍVEL
# - NUNCA aparece ao pular ou planar!
# - NUNCA aparece enquanto a animação de transformação ainda está acontecendo!
# - SÓ aparece depois que a transformação acabou e o poder está gastando/recarregando!
# ============================================================================
func criar_barra_cooldown() -> void:
	barra_container = Node2D.new()
	barra_container.name = "BarraCooldown"
	barra_container.position = Vector2(0, -28)
	barra_container.visible = false # Começa invisível quando está cheia!
	add_child(barra_container)
	
	barra_fundo = Polygon2D.new()
	barra_fundo.polygon = PackedVector2Array([
		Vector2(-10, -1.5), Vector2(10, -1.5), Vector2(10, 1.5), Vector2(-10, 1.5)
	])
	barra_fundo.color = Color(0.08, 0.08, 0.1, 0.85)
	barra_container.add_child(barra_fundo)
	
	barra_preenchimento = Polygon2D.new()
	barra_preenchimento.position = Vector2(-9, 0)
	barra_preenchimento.polygon = PackedVector2Array([
		Vector2(0, -1), Vector2(18, -1), Vector2(18, 1), Vector2(0, 1)
	])
	barra_preenchimento.color = Color(0.25, 0.9, 0.45, 0.95)
	barra_container.add_child(barra_preenchimento)

func atualizar_barra_cooldown() -> void:
	if barra_container == null or barra_preenchimento == null:
		return
	
	if na_casinha or estado == "casinha" or not is_alive:
		barra_container.visible = false
		return
	
	# Enquanto está na animação de se transformar (Terra, Água, Gelo, Fumaça/Vapor ou Fogo),
	# a barra NÃO aparece e o cooldown NÃO começa!
	var transformando_ainda : bool = (
		(estado == "fogo" and fase_fogo == "virando") or
		(estado == "bola" and fase_pedra == "virando") or
		((estado == "poca" or estado == "gelo" or estado == "vapor") and fase_agua == "virando")
	)
	
	# Quando está no estado normal ou apenas pulando/planando com a barra cheia, fica oculta!
	var esta_cheio_parado : bool = (
		(estado == "normal" or estado == "planando") and
		not recarregando and
		tempo_atual >= tempo_maximo - 0.02
	)
	
	if transformando_ainda or esta_cheio_parado:
		barra_container.visible = false
		return
	
	# Só mostra quando a transformação terminou e o poder está gastando ou recarregando!
	barra_container.visible = true
	var proporcao : float = clampf(tempo_atual / maxf(tempo_maximo, 0.01), 0.0, 1.0)
	barra_preenchimento.scale.x = proporcao
	
	if recarregando:
		barra_preenchimento.color = Color(1.0, 0.3, 0.25, 0.95)
	else:
		barra_preenchimento.color = Color(1.0, 0.85, 0.25, 0.95)


# ============================================================================
# ANIMAÇÃO EXCLUSIVA DO GATO DE AR APERTANDO BOTÃO ("button_a")
# ============================================================================
func tocar_animacao_botao_ar() -> void:
	if elemento != "Ar" or not is_alive or na_casinha:
		return
	if tem_anim("button_a"):
		tocando_anim_botao_ar = true
		anim.play("button_a")


# ============================================================================
# ENTRAR NA CASINHA (Fim da fase!)
# - Toca a animação "enter_home_w", "enter_home_t", "enter_home_f" ou "enter_home_a".
# - A câmera para de acompanhar este gatinho individualmente, e quando todos
#   entrarem nas casinhas, a câmera mostra todas as casinhas antes de mudar de fase!
# ============================================================================
func obter_sufixo_elemento() -> String:
	if elemento == "Agua":
		return "w"
	elif elemento == "Terra":
		return "t"
	elif elemento == "Fogo":
		return "f"
	return "a"

func entrar_na_casinha(pos_cama: Vector2) -> void:
	if na_casinha or not is_alive:
		return
	voltar_normal()
	anim_desvirando = ""
	tocando_anim_botao_ar = false
	na_casinha = true
	estado = "casinha"
	velocity = Vector2.ZERO
	global_position.x = pos_cama.x
	
	if barra_container != null:
		barra_container.visible = false
	
	var nome_anim_casinha : String = "enter_home_" + obter_sufixo_elemento()
	if tem_anim(nome_anim_casinha):
		anim_casinha_terminou = false
		anim.play(nome_anim_casinha)
	else:
		# Enquanto você ainda não colocou os frames em enter_home_*, usa o idle na casinha!
		anim_casinha_terminou = false
		var nome_idle : String = "idle_" + obter_sufixo_elemento()
		tocar_ComFallback(nome_idle, "idle_t")
		get_tree().create_timer(0.6).timeout.connect(func(): anim_casinha_terminou = true)


# ============================================================================
# SISTEMA DE 3 DANOS PARA MORRER + ANIMAÇÃO DE DANO + SALTINHO DE MORTE MARIO
# ============================================================================
func atualizar_vidas_dificuldade(nova_vida_max: int) -> void:
	var diferenca : int = nova_vida_max - vida_maxima
	vida_maxima = nova_vida_max
	if diferenca > 0:
		vida_atual = min(vida_atual + diferenca, vida_maxima)
	else:
		vida_atual = min(vida_atual, vida_maxima)

func tomar_dano(dano: int = 1) -> void:
	if not is_alive or estado == "morto" or na_casinha or timer_invulneravel > 0.0:
		return
	
	vida_atual -= dano
	DiretorML.registrar_dano()
	print("Gatinho de ", elemento, " tomou dano! Vidas restantes: ", vida_atual, "/", vida_maxima)
	
	if vida_atual <= 0:
		die()
	else:
		timer_invulneravel = 1.0
		timer_anim_dano = 0.45
		velocity.y = -135.0
		velocity.x = -olhar_direcao * 80.0

func die() -> void:
	if not is_alive or na_casinha:
		return
	is_alive = false
	estado = "morto"
	anim_desvirando = ""
	if sfx_andar != null and sfx_andar.playing:
		sfx_andar.stop()
	if sfx_flutuar != null and sfx_flutuar.playing:
		sfx_flutuar.stop()
	tocar_som("morrer.wav")
	if barra_container != null:
		barra_container.visible = false
	DiretorML.registrar_morte()
	
	if has_node("CollisionShape2D"):
		$CollisionShape2D.set_deferred("disabled", true)
	if has_node("Area2D/CollisionShape2D"):
		$Area2D/CollisionShape2D.set_deferred("disabled", true)
	
	# Saltinho clássico de morte estilo Mario!
	velocity = Vector2(0, -230.0)
	tocar_anim_morte()
	
	await get_tree().create_timer(1.25).timeout
	get_tree().reload_current_scene()


# ============================================================================
# FUNÇÕES DE APOIO (TEMPO, DESVIRAR ANIMAÇÃO INVERSA E RASTRO DE GELO)
# ============================================================================
func gerenciar_recarga(delta: float) -> bool:
	if recarregando:
		tempo_atual += delta * 1.2
		if tempo_atual >= tempo_maximo:
			tempo_atual = tempo_maximo
			recarregando = false
		return true
	return false

func recuperar_tempo_normal(delta: float) -> void:
	if estado == "normal" or estado == "planando":
		anim.rotation = 0.0
		if tempo_atual < tempo_maximo:
			tempo_atual = minf(tempo_atual + delta * 0.6, tempo_maximo)

func voltar_normal() -> void:
	if estado != "normal":
		var estado_anterior : String = estado
		estado = "normal"
		fase_agua = ""
		fase_pedra = ""
		fase_fogo = ""
		timer_mola_ar = 0.0
		anim.rotation = 0.0
		if has_node("Area2D"):
			if $Area2D.is_in_group("ataque_terra"):
				$Area2D.remove_from_group("ataque_terra")
			if $Area2D.is_in_group("bola_fogo"):
				$Area2D.remove_from_group("bola_fogo")
			if $Area2D.is_in_group("ataque_fogo"):
				$Area2D.remove_from_group("ataque_fogo")
		
		iniciar_animacao_desvirar(estado_anterior)

func forcar_volta_normal() -> void:
	voltar_normal()
	recarregando = true

func iniciar_animacao_desvirar(estado_anterior: String) -> void:
	if estado_anterior == "poca":
		if tem_anim("unpoca_w"):
			anim_desvirando = "unpoca_w"
			anim.play("unpoca_w")
		elif tem_anim("poca_w"):
			anim_desvirando = "poca_w"
			anim.play_backwards("poca_w")
	elif estado_anterior == "gelo":
		if tem_anim("ungelo_w"):
			anim_desvirando = "ungelo_w"
			anim.play("ungelo_w")
		elif tem_anim("gelo_w"):
			anim_desvirando = "gelo_w"
			anim.play_backwards("gelo_w")
	elif estado_anterior == "vapor":
		if tem_anim("unvapor_w"):
			anim_desvirando = "unvapor_w"
			anim.play("unvapor_w")
		elif tem_anim("vapor_w"):
			anim_desvirando = "vapor_w"
			anim.play_backwards("vapor_w")
	elif estado_anterior == "bola":
		if tem_anim("unstone_t"):
			anim_desvirando = "unstone_t"
			anim.play("unstone_t")
		elif tem_anim("turning_stone"):
			anim_desvirando = "turning_stone"
			anim.play_backwards("turning_stone")
	elif estado_anterior == "fogo":
		if tem_anim("unfire_f"):
			anim_desvirando = "unfire_f"
			anim.play("unfire_f")
		elif tem_anim("turning_fire_f"):
			anim_desvirando = "turning_fire_f"
			anim.play_backwards("turning_fire_f")
		elif tem_anim("fire_f"):
			anim_desvirando = "fire_f"
			anim.play_backwards("fire_f")

var ultimo_gelo_pos : Vector2 = Vector2.ZERO
func criar_rastro_gelo() -> void:
	if global_position.distance_to(ultimo_gelo_pos) > 16.0:
		ultimo_gelo_pos = global_position
		var pista = CENA_RASTRO_GELO.instantiate()
		var cena_atual = get_tree().current_scene
		if cena_atual != null:
			cena_atual.add_child(pista)
		else:
			get_parent().add_child(pista)
		pista.global_position = global_position + Vector2(0, 1)

func esta_no_gelo() -> bool:
	for pista in get_tree().get_nodes_in_group("gelo_chao"):
		var dx = abs(global_position.x - pista.global_position.x)
		var dy = abs(global_position.y - pista.global_position.y)
		if dx < 18.0 and dy < 12.0:
			return true
	return false


# ============================================================================
# MODO 2 PLAYERS (SÓ 2 GATOS NA TELA + TECLA DE MUDANÇA DE ELEMENTO!)
# ============================================================================
func verificar_troca_2_jogadores() -> void:
	if DiretorML.quantidade_jogadores != 2:
		return
	
	var acao_troca : String = "trocar" + str(player_id)
	if InputMap.has_action(acao_troca) and Input.is_action_just_pressed(acao_troca):
		trocar_elemento_do_gato()

func trocar_elemento_do_gato() -> void:
	voltar_normal()
	anim_desvirando = ""
	
	var elemento_outro_gato : String = ""
	for p in get_tree().get_nodes_in_group("player"):
		if p is CharacterBody2D and p != self and p.is_alive and not p.na_casinha:
			elemento_outro_gato = p.elemento
			break
	
	var ordem : Array[String] = ["Agua", "Fogo", "Terra", "Ar"]
	var idx_atual : int = ordem.find(elemento)
	
	for i in range(1, ordem.size() + 1):
		var proximo : String = ordem[(idx_atual + i) % ordem.size()]
		if proximo != elemento_outro_gato:
			elemento = proximo
			break
	
	print("[2 Players] Jogador ", player_id, " transformou seu gato para o elemento: ", elemento)
	atualizar_animacoes()

func apertou_acao(acao_base: String) -> bool:
	return Input.is_action_just_pressed(acao_base + str(player_id))

func segurando_acao(acao_base: String) -> bool:
	return Input.is_action_pressed(acao_base + str(player_id))

func obter_eixo(acao_esq: String, acao_dir: String) -> float:
	return Input.get_axis(acao_esq + str(player_id), acao_dir + str(player_id))


# ============================================================================
# BLOCO DE ANIMAÇÕES PARA OS 4 GATINHOS (100% controlado pelo AnimatedSprite2D!)
# ============================================================================
func tocar_anim_morte() -> void:
	if elemento == "Agua":
		tocar_ComFallback("die_w", "jump_w")
	elif elemento == "Terra":
		tocar_ComFallback("die_t", "jump_t")
	elif elemento == "Fogo":
		tocar_ComFallback("die_f", "jump_f")
	elif elemento == "Ar":
		tocar_ComFallback("die_a", "jump_a")

func atualizar_animacoes() -> void:
	if estado == "morto" or na_casinha or estado == "casinha":
		return

	# 1. Prioridade para animação de DANO
	if timer_anim_dano > 0.0:
		if elemento == "Agua" and tem_anim("hurt_w"):
			tocar("hurt_w")
			return
		elif elemento == "Terra" and tem_anim("hurt_t"):
			tocar("hurt_t")
			return
		elif elemento == "Fogo" and tem_anim("hurt_f"):
			tocar("hurt_f")
			return
		elif elemento == "Ar" and tem_anim("hurt_a"):
			tocar("hurt_a")
			return

	# 2. Se está tocando uma animação inversa ("desvirando"), espera terminar!
	if anim_desvirando != "":
		if anim.is_playing() and anim.animation == anim_desvirando:
			return
		else:
			anim_desvirando = ""

	# 3. Se o Gato de Ar está tocando a animação de apertar o botão ("button_a"):
	if elemento == "Ar" and tocando_anim_botao_ar:
		if anim.is_playing() and anim.animation == "button_a":
			return
		else:
			tocando_anim_botao_ar = false

	# 4. Animações normais e de poderes de cada Gatinho:
	if elemento == "Terra":
		if estado == "bola":
			if fase_pedra == "virando" and tem_anim("turning_stone"):
				tocar("turning_stone")
			else:
				fase_pedra = "rolando"
				tocar("stone")
		elif not is_on_floor():
			tocar("jump_t")
		elif velocity.x != 0:
			tocar("walk_t")
		else:
			tocar("idle_t")

	elif elemento == "Agua":
		if estado == "poca":
			if tem_anim("poca_w"):
				tocar("poca_w")
			else:
				fase_agua = "ativo"
		elif estado == "gelo":
			if tem_anim("gelo_w"):
				tocar("gelo_w")
			else:
				fase_agua = "ativo"
		elif estado == "vapor":
			if tem_anim("vapor_w"):
				tocar("vapor_w")
			else:
				fase_agua = "ativo"
		elif not is_on_floor():
			tocar_ComFallback("jump_w", "jump_t")
		elif velocity.x != 0:
			tocar_ComFallback("walk_w", "walk_t")
		else:
			tocar_ComFallback("idle_w", "idle_t")

	elif elemento == "Fogo":
		if estado == "fogo":
			if fase_fogo == "virando" and tem_anim("turning_fire_f"):
				tocar("turning_fire_f")
			elif tem_anim("fire_f"):
				fase_fogo = "queimando"
				tocar("fire_f")
			elif tem_anim("attack_f"):
				fase_fogo = "queimando"
				tocar("attack_f")
		elif not is_on_floor():
			tocar_ComFallback("jump_f", "jump_t")
		elif velocity.x != 0:
			tocar_ComFallback("walk_f", "walk_t")
		else:
			tocar_ComFallback("idle_f", "idle_t")

	elif elemento == "Ar":
		if estado == "dash" and tem_anim("dash"):
			tocar("dash")
		elif estado == "planando" and tem_anim("glide_a"):
			tocar("glide_a")
		elif not is_on_floor():
			tocar_ComFallback("jump_a", "jump_t")
		elif velocity.x != 0:
			tocar_ComFallback("walk_a", "walk_t")
		else:
			tocar_ComFallback("idle_a", "idle_t")

func tem_anim(nome: String) -> bool:
	return anim != null and anim.sprite_frames != null \
		and anim.sprite_frames.has_animation(nome) \
		and anim.sprite_frames.get_frame_count(nome) > 0

func tocar(nome: String) -> void:
	if tem_anim(nome) and anim.animation != nome:
		anim.play(nome)

func tocar_ComFallback(nome_ideal: String, nome_reserva: String) -> void:
	if tem_anim(nome_ideal):
		tocar(nome_ideal)
	else:
		tocar(nome_reserva)

func _on_animation_finished() -> void:
	# 1. Transformação da Terra (turning_stone -> rolando)
	if anim.animation == "turning_stone" and estado == "bola":
		fase_pedra = "rolando"
	# 2. Transformação do Fogo (turning_fire_f -> queimando)
	elif anim.animation == "turning_fire_f" and estado == "fogo":
		fase_fogo = "queimando"
		tocar_som("queimar.wav")
	# 3. Transformações da Água, Gelo e Fumaça/Vapor (poca_w, gelo_w, vapor_w -> ativo)
	elif (anim.animation == "poca_w" and estado == "poca") or \
		 (anim.animation == "gelo_w" and estado == "gelo") or \
		 (anim.animation == "vapor_w" and estado == "vapor"):
		fase_agua = "ativo"
	# 4. Animação de apertar botão do Gato de Ar ("button_a")
	elif anim.animation == "button_a":
		tocando_anim_botao_ar = false
	# 5. Animação de entrar na casinha ("enter_home_w", "enter_home_t", "enter_home_f", "enter_home_a")
	elif anim.animation.begins_with("enter_home_"):
		anim_casinha_terminou = true
	# 6. Animação inversa ("desvirando")
	elif anim.animation == anim_desvirando:
		anim_desvirando = ""


# ============================================================================
# SISTEMA DE ÁUDIO DO GATINHO (Pasta res://sounds/)
# ============================================================================
func configurar_audios() -> void:
	DiretorML.garantir_musica_fase()
	
	sfx_andar = AudioStreamPlayer.new()
	sfx_andar.name = "SFX_Andar"
	sfx_andar.stream = DiretorML.carregar_som("andar.wav")
	add_child(sfx_andar)
	
	sfx_flutuar = AudioStreamPlayer.new()
	sfx_flutuar.name = "SFX_Flutuar"
	sfx_flutuar.stream = DiretorML.carregar_som("flutuar.wav")
	add_child(sfx_flutuar)

func tocar_som(nome_arquivo: String, volume_db: float = 0.0) -> void:
	DiretorML.tocar_som(nome_arquivo, volume_db)

func atualizar_sons_continuos() -> void:
	if not is_alive or estado == "morto" or na_casinha or estado == "casinha":
		if sfx_andar != null and sfx_andar.playing:
			sfx_andar.stop()
		if sfx_flutuar != null and sfx_flutuar.playing:
			sfx_flutuar.stop()
		return
	
	# 1. Som de andar (enquanto caminha no chão no estado normal)
	var andando_no_chao : bool = (estado == "normal" and is_on_floor() and abs(velocity.x) > 10.0 and timer_anim_dano <= 0.0 and anim_desvirando == "")
	if sfx_andar != null and sfx_andar.stream != null:
		if andando_no_chao:
			if not sfx_andar.playing:
				sfx_andar.play()
		else:
			if sfx_andar.playing:
				sfx_andar.stop()
	
	# 2. Som de flutuar (enquanto plana com o Gato de Ar ou flutua como Vapor da Água)
	var flutuando_no_ar : bool = (estado == "planando" or estado == "vapor")
	if sfx_flutuar != null and sfx_flutuar.stream != null:
		if flutuando_no_ar:
			if not sfx_flutuar.playing:
				sfx_flutuar.play()
		else:
			if sfx_flutuar.playing:
				sfx_flutuar.stop()
