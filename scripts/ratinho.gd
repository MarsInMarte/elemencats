extends Area2D

# ============================================================================
# RATINHO INIMIGO (Baseado 100% no saw.gd e enemy.gd das aulas!)
# ============================================================================
# COMO FUNCIONA:
#   - Anda de um lado para o outro até 'distance' pixels (igual ao saw.gd).
#   - A velocidade dele é ajustada em tempo real pelo Machine Learning (DiretorML)!
#   - Se encostar num gatinho normal -> tira 1 ponto de vida (tomar_dano(1)).
#     (No nível Normal, o gatinho morre ao tomar 3 danos!).
#   - COMO OS GATINHOS DERROTAM O RATINHO:
#       1. Gatinho de Água em LÍQUIDO ("poca") -> Afoga o ratinho sozinho!
#       2. Gatinho de Terra em BOLA ("bola")   -> Atropela e derrota o ratinho!
#       3. Gatinho de Fogo em FOGO ("fogo")    -> Queima e derrota o ratinho!
#       4. Gatinho de Água em GELO ("gelo")    -> Se estiver deslizando, atropela!
#       5. Gatinho de Ar (Bola de Ar)          -> Sopra e joga o ratinho longe!
#
# ANIMAÇÕES do AnimatedSprite2D:
#   - "walk" (ou "default") -> andando em loop
#   - "death"               -> morrendo (sem loop)
#   - "drown"               -> afogando na água (opcional, sem loop)
# ============================================================================

@export var speed : float = 45.0
@export var distance : float = 48.0

var dir : Vector2 = Vector2.RIGHT
var is_alive : bool = true
@onready var start_position : Vector2 = global_position

func _ready() -> void:
	add_to_group("enemies")
	body_entered.connect(_on_body_entered)
	area_entered.connect(_on_area_entered)
	
	# Verifica se já tem arte no AnimatedSprite2D (ou se o usuário criou um segundo AnimatedSprite2D)
	var sprite_node : AnimatedSprite2D = obter_sprite()
	if sprite_node != null and sprite_node.sprite_frames != null:
		if sprite_node.sprite_frames.has_animation("walk") and sprite_node.sprite_frames.get_frame_count("walk") > 0:
			sprite_node.play("walk")
		elif sprite_node.sprite_frames.has_animation("default") and sprite_node.sprite_frames.get_frame_count("default") > 0:
			sprite_node.play("default")
	else:
		criar_visual_provisorio()

func obter_sprite() -> AnimatedSprite2D:
	if has_node("AnimatedSprite2D2") and $AnimatedSprite2D2.sprite_frames != null:
		return $AnimatedSprite2D2
	if has_node("AnimatedSprite2D") and $AnimatedSprite2D.sprite_frames != null:
		return $AnimatedSprite2D
	return null

func _physics_process(delta: float) -> void:
	if not is_alive:
		return
	
	# Pega o multiplicador do Machine Learning (DiretorML) para deixar mais fácil ou difícil!
	var mult_ml : float = DiretorML.multiplicador_velocidade_ratos
	
	global_position += dir * (speed * mult_ml) * delta
	
	# Vira o sprite quando muda de lado (igual na aula!)
	var sprite_node : AnimatedSprite2D = obter_sprite()
	if sprite_node != null:
		sprite_node.flip_h = dir.x < 0
	
	# Quando anda a distância máxima, inverte a direção (igualzinho ao saw.gd!)
	if global_position.distance_to(start_position) >= distance:
		dir = -dir
		start_position = global_position

# Quando encosta num Gatinho (CharacterBody2D)
func _on_body_entered(body: Node) -> void:
	if not is_alive or not body.is_in_group("player") or not (body is CharacterBody2D):
		return
	
	# 1. Gato de Água em estado LÍQUIDO ("poca") -> Afoga o ratinho sozinho!
	if body.estado == "poca":
		afogar()
		return
	
	# 2. Gato de Terra em BOLA ("bola"), Gato de Fogo em FOGO ("fogo") ou Água em GELO deslizando -> Derrota!
	if body.estado == "bola" or body.estado == "fogo" or (body.estado == "gelo" and abs(body.velocity.x) > 15.0):
		receber_dano(1)
		return
	
	# Caso contrário (gatinho em estado normal), o ratinho causa 1 dano no gatinho!
	if body.has_method("tomar_dano"):
		body.tomar_dano(1)
	elif body.has_method("die"):
		body.die()

# Quando uma Area2D de gatinho encosta no ratinho
func _on_area_entered(area: Area2D) -> void:
	if not is_alive:
		return
	var dono = area.get_parent()
	# Se a Area2D for do Gato de Água em estado líquido ("poca") -> Afoga o ratinho!
	if dono and "estado" in dono and dono.estado == "poca":
		afogar()
		return
	# Se a Area2D for do Gato de Terra em bola ou do Gato de Fogo transformado em fogo -> Derrota!
	if area.is_in_group("ataque_terra") or area.is_in_group("bola_fogo") or (dono and "estado" in dono and dono.estado == "fogo"):
		receber_dano(1)

# Chamada quando o Gato de Água em estado líquido ("poca") afoga o ratinho!
func afogar() -> void:
	if not is_alive:
		return
	print("Ratinho afogado pelo Gato de Água!")
	receber_dano(1, true)

# Chamada quando o ratinho é derrotado (por Água, Terra ou Fogo)
func receber_dano(_dano: int = 1, foi_afogado: bool = false) -> void:
	if not is_alive:
		return
	is_alive = false
	
	# DESATIVA IMEDIATAMENTE A COLISÃO (igual no enemy.gd da aula!) para o CollisionShape sumir na hora!
	set_deferred("monitoring", false)
	set_deferred("monitorable", false)
	if has_node("CollisionShape2D"):
		$CollisionShape2D.set_deferred("disabled", true)
	for c in find_children("*", "CollisionShape2D", true, false):
		c.set_deferred("disabled", true)
	
	var sprite_node : AnimatedSprite2D = obter_sprite()
	if sprite_node != null and sprite_node.sprite_frames != null:
		var sf : SpriteFrames = sprite_node.sprite_frames
		if foi_afogado and sf.has_animation("drown") and sf.get_frame_count("drown") > 0:
			sprite_node.play("drown")
			if not sf.get_animation_loop("drown"):
				await sprite_node.animation_finished
			else:
				await get_tree().create_timer(0.35).timeout
		elif sf.has_animation("death") and sf.get_frame_count("death") > 0:
			sprite_node.play("death")
			if not sf.get_animation_loop("death"):
				await sprite_node.animation_finished
			else:
				await get_tree().create_timer(0.35).timeout
		else:
			await get_tree().create_timer(0.25).timeout
	else:
		await get_tree().create_timer(0.25).timeout
	
	# Remove o nó do ratinho completamente da cena (junto com o CollisionShape2D!)
	queue_free()

# Chamada automaticamente pela Bola de Ar (bola_ar.gd) -> Empurra o ratinho para longe!
func soprar(direcao_vento: float) -> void:
	global_position.x += direcao_vento * 32.0
	start_position = global_position
	dir = Vector2(sign(direcao_vento), 0)

func criar_visual_provisorio() -> void:
	var corpo = Polygon2D.new()
	corpo.polygon = PackedVector2Array([Vector2(-7, -8), Vector2(7, -8), Vector2(9, 0), Vector2(-7, 0)])
	corpo.color = Color(0.55, 0.55, 0.6, 1.0)
	add_child(corpo)
	
	var orelha = Polygon2D.new()
	orelha.polygon = PackedVector2Array([Vector2(2, -11), Vector2(6, -11), Vector2(6, -7), Vector2(2, -7)])
	orelha.color = Color(0.95, 0.65, 0.7, 1.0)
	add_child(orelha)
