extends StaticBody2D

# ============================================================================
# OBSTÁCULO / PAREDE QUEIMÁVEL PELO GATO DE FOGO (obstaculo_queimavel.gd)
# ============================================================================
# IMPORTANTE:
#   - Nenhuma cor (modulate) ou tamanho (scale) é modificado por código!
#   - O visual depende apenas do seu AnimatedSprite2D ("parado" e "queimando").
#   - Quando o Gato de Fogo já terminou a animação de se tornar fogo
#     (estado == "fogo" e fase_fogo == "queimando") e encosta neste obstáculo:
#       1. Desativa toda a colisão física (os gatinhos já podem atravessar!).
#       2. Toca a animação "queimando" até o último frame e para nele.
#       3. Fica lá no cenário (queimado/destruído e sem colisão) sem sumir!
#          (Se quiser que algum suma, basta marcar 'sumir_depois_de_queimar = true' no Inspector).
# ============================================================================

@export var life : int = 1
@export var tempo_queimando : float = 0.6
@export var sumir_depois_de_queimar : bool = false
@export var tempo_depois_de_queimar : float = 1.0
@export var propagar_fogo : bool = true
@export var margem_vizinho : float = 6.0

var queimando : bool = false

@onready var anim : AnimatedSprite2D = get_node_or_null("AnimatedSprite2D")

func _ready() -> void:
	add_to_group("queimavel")
	if tem_animacao("parado"):
		anim.play("parado")
	elif not tem_animacao("queimando"):
		criar_visual_provisorio()

func _physics_process(_delta: float) -> void:
	if queimando:
		return
	
	# Verifica se o Gato de Fogo (já transformado em fogo: fase_fogo == "queimando")
	# está encostando na área deste obstáculo!
	var area_contato := pegar_area_global().grow(14.0)
	for p in get_tree().get_nodes_in_group("player"):
		if p is CharacterBody2D and p.elemento == "Fogo" and p.estado == "fogo":
			if ("fase_fogo" in p) and p.fase_fogo != "queimando":
				continue
			var retangulo_gato := Rect2(p.global_position + Vector2(-15, -26), Vector2(30, 28))
			if area_contato.intersects(retangulo_gato):
				queimar(false, 1)
				break

# Chamada quando o Gato de Fogo encosta ou quando o fogo se espalha de um vizinho
func queimar(forcar : bool = false, dano : int = 1) -> void:
	if queimando:
		return
	
	if not forcar:
		life -= dano
		if life > 0:
			return
	
	queimando = true
	DiretorML.tocar_som("queimar.wav")
	print(name, " foi queimado pelo Gato de Fogo!")
	
	# Desativa imediatamente a colisão física para que os gatinhos possam passar!
	desativar_colisoes()
	
	if propagar_fogo:
		get_tree().create_timer(tempo_queimando * 0.4).timeout.connect(espalhar_fogo)
	
	# Toca a animação "queimando" e trava no último frame (sem sumir do cenário!)
	if tem_animacao("queimando"):
		anim.play("queimando")
		var sf : SpriteFrames = anim.sprite_frames
		var qtd_frames : int = sf.get_frame_count("queimando")
		var fps : float = maxf(sf.get_animation_speed("queimando"), 1.0)
		if sf.get_animation_loop("queimando"):
			var duracao : float = float(qtd_frames) / fps
			await get_tree().create_timer(duracao).timeout
		else:
			await anim.animation_finished
		anim.pause()
		if qtd_frames > 0:
			anim.frame = qtd_frames - 1
	else:
		await get_tree().create_timer(tempo_queimando).timeout
	
	# Se você tiver colocado uma animação "queimado" separada, toca ela:
	if tem_animacao("queimado"):
		anim.play("queimado")
	
	# Por padrão (sumir_depois_de_queimar = false), o obstáculo NÃO some:
	# ele permanece no cenário no estado final queimado e sem colisão!
	if sumir_depois_de_queimar:
		await get_tree().create_timer(tempo_depois_de_queimar).timeout
		visible = false
		queue_free()

func desativar_colisoes() -> void:
	for c in find_children("*", "CollisionShape2D", true, false):
		c.set_deferred("disabled", true)
	for c in find_children("*", "CollisionPolygon2D", true, false):
		c.set_deferred("disabled", true)

func espalhar_fogo(alcance_extra : float = 0.0) -> void:
	if not is_inside_tree():
		return
	var minha_area := pegar_area_global().grow(margem_vizinho + alcance_extra)
	for outro in get_tree().get_nodes_in_group("queimavel"):
		if outro == self or not is_instance_valid(outro) or outro.queimando:
			continue
		if outro.has_method("pegar_area_global") and minha_area.intersects(outro.pegar_area_global()):
			outro.queimar(true)
			if alcance_extra > 0.0:
				get_tree().create_timer(0.25).timeout.connect(func():
					if is_instance_valid(outro):
						outro.espalhar_fogo(alcance_extra)
				)

# COMBO AR + FOGO (Propagação pelo vento da Bola de Ar!)
func soprar(_direcao_vento : float) -> void:
	if queimando:
		print("Combo Ar + Fogo! O vento espalhou o fogo para obstáculos distantes!")
		espalhar_fogo(90.0)

func pegar_area_global() -> Rect2:
	var area := Rect2()
	var primeira := true
	for c in find_children("*", "CollisionShape2D", true, false):
		if c.shape == null or c.disabled:
			continue
		var r : Rect2 = c.global_transform * c.shape.get_rect()
		area = r if primeira else area.merge(r)
		primeira = false
	if primeira:
		area = Rect2(global_position - Vector2(12, 12), Vector2(24, 24))
	return area

func tem_animacao(nome: String) -> bool:
	return anim != null and anim.sprite_frames != null \
		and anim.sprite_frames.has_animation(nome) \
		and anim.sprite_frames.get_frame_count(nome) > 0

func criar_visual_provisorio() -> void:
	for c in find_children("*", "CollisionShape2D", true, false):
		if c.shape == null:
			continue
		var r : Rect2 = c.shape.get_rect()
		var poligono = Polygon2D.new()
		poligono.polygon = PackedVector2Array([
			r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)])
		poligono.color = Color(0.5, 0.32, 0.15, 1.0)
		poligono.transform = c.transform
		add_child(poligono)
