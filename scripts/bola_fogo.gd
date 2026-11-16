class_name BolaFogo
extends Area2D

# ============================================================================
# BOLA DE FOGO (Lançada pelo Gatinho de Fogo em TODAS AS DIREÇÕES!)
# ============================================================================
# Interações que ela faz automaticamente quando bate em algo:
#   1. Parede/Objeto queimável (obstaculo_queimavel.gd) -> chama queimar()
#   2. Chão rachado pela Terra (chao_rachado.gd)        -> chama acender_fogueira() (ilumina!)
#   3. Gatinho de Água em forma de POÇA ("poca")        -> chama virar_vapor() (combo Água+Fogo!)
#   4. Inimigo (ratinho)                                -> chama receber_dano()
# ============================================================================

@export var damage : int = 1                # Dano causado pela bola
@export var attack_speed : float = 0.35     # Tempo entre um tiro e outro
@export var ball_velocity : float = 360.0   # Velocidade do projétil
@export var tempo_vida : float = 1.5        # Some sozinha depois de 1.5 segundos
@export var girar_visual : bool = false     # Liga se quiser que o sprite fique girando

# Agora suporta tanto direção em todas as direções (Vector2) quanto horizontal (float)!
var direcao_vetor : Vector2 = Vector2.RIGHT
var direcao : float = 1.0
var dono : Node = null       # Quem atirou (para não acertar a si mesmo)
var ja_explodiu : bool = false
var usando_provisorio : bool = false

@onready var anim : AnimatedSprite2D = $AnimatedSprite2D

func _ready() -> void:
	add_to_group("ataque_fogo")
	DiretorML.tocar_som("bola_fogo.wav")
	
	# Se quem atirou só definiu 'direcao' (float) e não 'direcao_vetor', converte automático
	if direcao_vetor == Vector2.ZERO:
		direcao_vetor = Vector2(direcao, 0).normalized()
	else:
		direcao_vetor = direcao_vetor.normalized()
	
	# Rotaciona o sprite na direção do tiro (direita, esquerda, cima, baixo ou diagonal!)
	anim.rotation = direcao_vetor.angle()
	
	if tem_animacao("voando"):
		anim.play("voando")
	else:
		# Sem arte ainda: desenha um círculo laranja provisório
		usando_provisorio = true
		anim.add_child(criar_circulo(6.0, Color(1.0, 0.35, 0.05, 0.9)))
		anim.add_child(criar_circulo(3.0, Color(1.0, 0.9, 0.3, 1.0)))
	
	body_entered.connect(_on_body_entered)
	area_entered.connect(_on_area_entered)

func _physics_process(delta: float) -> void:
	if ja_explodiu:
		return
	
	# Move a bola em QUALQUER direção (horizontal, vertical ou diagonal)
	position += direcao_vetor * ball_velocity * delta
	
	if girar_visual or usando_provisorio:
		anim.rotation += 12.0 * delta
	
	tempo_vida -= delta
	if tempo_vida <= 0:
		explodir()

func _on_body_entered(body: Node) -> void:
	if ja_explodiu or body == dono:
		return
	
	# INTERAÇÃO COM GATINHO DE ÁGUA: Fogo + Poça de Água = Nuvem de Vapor!
	if body.is_in_group("player"):
		if "elemento" in body and body.elemento == "Agua" and body.estado == "poca":
			if body.has_method("virar_vapor"):
				body.virar_vapor()
				explodir()
		return
	
	aplicar_efeito(body)
	explodir()

func _on_area_entered(area: Area2D) -> void:
	if ja_explodiu:
		return
	var alvo = area.get_parent()
	if alvo == dono:
		return
	
	# Se acertou a Area2D do Gatinho de Água em forma de poça -> vira Vapor!
	if area.is_in_group("player") and alvo and "elemento" in alvo:
		if alvo.elemento == "Agua" and alvo.estado == "poca" and alvo.has_method("virar_vapor"):
			alvo.virar_vapor()
			explodir()
		return
	
	if alvo and not alvo.is_in_group("player"):
		if aplicar_efeito(alvo):
			explodir()

func aplicar_efeito(alvo: Node) -> bool:
	var acertou := false
	# 1. Queima obstáculos queimáveis (madeira, cipó)
	if alvo.has_method("queimar"):
		alvo.queimar(false, damage)
		acertou = true
	# 2. INTERAÇÃO TERRA + FOGO: Acende e ilumina o chão que o Gato de Terra rachou!
	if alvo.has_method("acender_fogueira"):
		alvo.acender_fogueira()
		acertou = true
	# 3. Causa dano em inimigos
	if alvo.has_method("receber_dano"):
		alvo.receber_dano(damage)
		acertou = true
	return acertou

func explodir() -> void:
	if ja_explodiu:
		return
	ja_explodiu = true
	set_deferred("monitoring", false)
	if has_node("Faiscas"):
		$Faiscas.emitting = false
	
	if tem_animacao("explosao"):
		anim.rotation = 0.0
		anim.play("explosao")
		await anim.animation_finished
		queue_free()
	else:
		var tween = create_tween()
		tween.tween_property(anim, "scale", Vector2(2.0, 2.0), 0.12)
		tween.parallel().tween_property(anim, "modulate:a", 0.0, 0.12)
		tween.tween_callback(queue_free)

func tem_animacao(nome: String) -> bool:
	return anim.sprite_frames != null \
		and anim.sprite_frames.has_animation(nome) \
		and anim.sprite_frames.get_frame_count(nome) > 0

func criar_circulo(r: float, cor: Color) -> Polygon2D:
	var pontos = PackedVector2Array()
	for i in 12:
		var angulo = TAU * i / 12.0
		pontos.append(Vector2(cos(angulo), sin(angulo)) * r)
	var poligono = Polygon2D.new()
	poligono.polygon = pontos
	poligono.color = cor
	return poligono
