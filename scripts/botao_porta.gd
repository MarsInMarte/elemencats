extends Area2D

# ============================================================================
# BOTÃO QUE ABRE PORTA OU CRIA PONTE (botao_porta.gd)
# ============================================================================
# REGRAS DE QUEM PODE APERTAR O BOTÃO:
#   - O botão SÓ pode ser ativado por:
#       1. Gelo   (Gato de Água no estado "gelo")  -> animação só no botão
#       2. Fumaça (Gato de Água no estado "vapor") -> animação só no botão
#       3. Gato do Ar (Gato com elemento == "Ar")  -> toca animação "button_a"
#          no Gato de Ar E a animação "pressionado" no botão!
#
# COMO USAR PARA PORTA OU PONTE:
#   - No Inspector, arraste uma Porta (porta.tscn) ou uma Ponte (ponte.tscn)
#     para a propriedade 'porta_alvo'.
#   - Nenhuma cor ou tamanho é alterado via código; use o AnimatedSprite2D
#     com as animações "solto" e "pressionado"!
# ============================================================================

@export var porta_alvo : NodePath
@export var fica_aberto_para_sempre : bool = true

var pressionado : bool = false

func _ready() -> void:
	area_entered.connect(_on_area_entered)
	atualizar_visual()

func _physics_process(_delta: float) -> void:
	var tem_ativador_valido : bool = false
	var gato_ativador : CharacterBody2D = null
	
	# Verifica se algum corpo em cima do botão é Gelo, Fumaça (Vapor) ou Gato do Ar
	for body in get_overlapping_bodies():
		if body is CharacterBody2D and body.is_in_group("player") and body.is_alive:
			if pode_apertar_botao(body):
				tem_ativador_valido = true
				gato_ativador = body
				break
	
	if tem_ativador_valido and not pressionado:
		ativar_botao(gato_ativador)
	elif not tem_ativador_valido and pressionado and not fica_aberto_para_sempre:
		desativar_botao()

# Regra: Só Gelo ("gelo"), Fumaça ("vapor") ou Gato do Ar ("Ar") podem apertar o botão!
func pode_apertar_botao(gato: CharacterBody2D) -> bool:
	if gato.elemento == "Ar":
		return true
	if gato.elemento == "Agua" and (gato.estado == "gelo" or gato.estado == "vapor"):
		return true
	return false

# Também permite que a Bola de Ar ou a Area2D do Gato ative o botão!
func _on_area_entered(area: Area2D) -> void:
	if area.is_in_group("bola_ar"):
		ativar_botao(null)
	else:
		var dono = area.get_parent()
		if dono is CharacterBody2D and dono.is_in_group("player") and pode_apertar_botao(dono):
			ativar_botao(dono)

func ativar_botao(gato_ativador: CharacterBody2D = null) -> void:
	if pressionado:
		return
	pressionado = true
	
	# Se quem apertou o botão foi o Gato de Ar, toca a animação "button_a" nele!
	# (Para Gelo e Fumaça, a animação acontece apenas no próprio botão)
	if gato_ativador != null and gato_ativador.elemento == "Ar":
		if gato_ativador.has_method("tocar_animacao_botao_ar"):
			gato_ativador.tocar_animacao_botao_ar()
	
	atualizar_visual()
	
	var alvo = get_node_or_null(porta_alvo)
	if alvo and alvo.has_method("abrir"):
		alvo.abrir()

func desativar_botao() -> void:
	if not pressionado:
		return
	pressionado = false
	atualizar_visual()
	
	var alvo = get_node_or_null(porta_alvo)
	if alvo and alvo.has_method("fechar"):
		alvo.fechar()

func atualizar_visual() -> void:
	var tem_sprite : bool = has_node("AnimatedSprite2D") and $AnimatedSprite2D.sprite_frames != null
	if tem_sprite:
		if has_node("Polygon2D"):
			$Polygon2D.visible = false
		if pressionado and $AnimatedSprite2D.sprite_frames.has_animation("pressionado"):
			$AnimatedSprite2D.play("pressionado")
		elif not pressionado and $AnimatedSprite2D.sprite_frames.has_animation("solto"):
			$AnimatedSprite2D.play("solto")
