class_name BolaAr
extends Area2D

# ============================================================================
# BOLA DE AR (Lançada pelo Gatinho de Ar em TODAS AS DIREÇÕES!)
# ============================================================================
# Interações que ela faz automaticamente quando bate em algo:
#   1. COMBO AR + ÁGUA:  Se acertar a Água em forma de POÇA ("poca") -> vira Cubo de Gelo!
#   2. COMBO AR + TERRA: Se acertar o Gato de Terra parado em BOLA ("bola") ->
#                        dá um SUPER PULO TIPO MOLA no Gato de Terra!
#   3. COMBO AR + FOGO:  Se acertar um obstáculo queimando (obstaculo_queimavel.gd) ->
#                        PROPAGAÇÃO DE VENTO! Espalha o fogo muito mais longe em sequência!
#   4. Ratinhos / Vapor: Sopra e empurra para longe!
# ============================================================================

@export var damage : int = 1
@export var attack_speed : float = 0.28
@export var ball_velocity : float = 380.0
@export var tempo_vida : float = 1.5
@export var girar_visual : bool = false

var direcao_vetor : Vector2 = Vector2.RIGHT
var direcao : float = 1.0
var dono : Node = null
var ja_explodiu : bool = false
var usando_provisorio : bool = false

@onready var anim : AnimatedSprite2D = $AnimatedSprite2D

func _ready() -> void:
	add_to_group("ataque_ar")
	
	if direcao_vetor == Vector2.ZERO:
		direcao_vetor = Vector2(direcao, 0).normalized()
	else:
		direcao_vetor = direcao_vetor.normalized()
	
	# Rotaciona o sprite na direção do tiro (cima, baixo, lados ou diagonal, igual ao Fogo!)
	anim.rotation = direcao_vetor.angle()
	
	if tem_animacao("voando"):
		anim.play("voando")
	else:
		usando_provisorio = true
		anim.add_child(criar_circulo(6.0, Color(0.65, 0.95, 1.0, 0.85)))
		anim.add_child(criar_circulo(3.0, Color(0.95, 1.0, 1.0, 1.0)))
	
	body_entered.connect(_on_body_entered)
	area_entered.connect(_on_area_entered)

func _physics_process(delta: float) -> void:
	if ja_explodiu:
		return
	
	# Move a bola de ar em QUALQUER direção (horizontal, vertical ou diagonal!)
	position += direcao_vetor * ball_velocity * delta
	
	if girar_visual or usando_provisorio:
		anim.rotation += 15.0 * delta
	
	tempo_vida -= delta
	if tempo_vida <= 0:
		explodir()

func _on_body_entered(body: Node) -> void:
	if ja_explodiu or body == dono:
		return
	
	if body.is_in_group("player"):
		if interagir_com_gatinho(body):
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
	
	if area.is_in_group("player") and alvo:
		if interagir_com_gatinho(alvo):
			explodir()
		return
	
	if alvo and not alvo.is_in_group("player"):
		if aplicar_efeito(alvo):
			explodir()

func interagir_com_gatinho(gatinho: Node) -> bool:
	if not ("elemento" in gatinho):
		return false
	
	# 1. COMBO AR + ÁGUA: Congela a poça de água em Cubo de Gelo!
	if gatinho.elemento == "Agua":
		if gatinho.estado == "poca" and gatinho.has_method("virar_gelo"):
			gatinho.virar_gelo()
			return true
		elif gatinho.estado == "vapor":
			gatinho.velocity = direcao_vetor * 180.0
			return true
	
	# 2. COMBO AR + TERRA (Rampa de Impulso / Mola!):
	# Quando o Gato de Terra está em forma de Bola de Pedra, a Bola de Ar dá um super impulso tipo mola!
	elif gatinho.elemento == "Terra" and gatinho.estado == "bola":
		if gatinho.has_method("impulso_mola_ar"):
			gatinho.impulso_mola_ar(direcao_vetor)
			return true
	
	return false

func aplicar_efeito(alvo: Node) -> bool:
	var acertou := false
	# 3. COMBO AR + FOGO (Propagação!): Se acertar algo queimando, espalha o fogo longe!
	if alvo.has_method("soprar"):
		alvo.soprar(direcao)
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
