extends StaticBody2D

# ============================================================================
# PORTA OU PONTE ACIONADA POR BOTÃO (porta.gd)
# ============================================================================
# COMO FUNCIONA (Escolha 'tipo_objeto' no Inspector!):
#   1. Se tipo_objeto == "Porta":
#      - Começa FECHADA (visível e com colisão bloqueando a passagem).
#      - Quando o BotaoPorta é ativado -> abre a porta (desativa a colisão)!
#   2. Se tipo_objeto == "Ponte":
#      - Começa DESATIVADA (invisível e sem colisão — existe um buraco!).
#      - Quando o BotaoPorta é ativado -> CRIA A PONTE (aparece e ativa a colisão
#        para os gatinhos conseguirem andar por cima dela)!
#
# COMO COLOCAR SUA ARTE (AnimatedSprite2D):
#   - Crie as animações "fechada" e "aberta" no nó AnimatedSprite2D.
#   - Nenhuma cor ou tamanho é modificado via código!
# ============================================================================

@export_enum("Porta", "Ponte") var tipo_objeto : String = "Porta"

var esta_aberta : bool = false

func _ready() -> void:
	aplicar_estado()

func abrir() -> void:
	if esta_aberta:
		return
	esta_aberta = true
	aplicar_estado()

func fechar() -> void:
	if not esta_aberta:
		return
	esta_aberta = false
	aplicar_estado()

func aplicar_estado() -> void:
	var tem_sprite : bool = has_node("AnimatedSprite2D") and $AnimatedSprite2D.sprite_frames != null
	if tem_sprite and has_node("Polygon2D"):
		$Polygon2D.visible = false
	
	if tipo_objeto == "Porta":
		# PORTA: Quando abre, desativa a colisão para liberar passagem!
		if has_node("CollisionShape2D"):
			$CollisionShape2D.set_deferred("disabled", esta_aberta)
		
		if tem_sprite:
			if esta_aberta and $AnimatedSprite2D.sprite_frames.has_animation("aberta"):
				$AnimatedSprite2D.play("aberta")
			elif not esta_aberta and $AnimatedSprite2D.sprite_frames.has_animation("fechada"):
				$AnimatedSprite2D.play("fechada")
			else:
				visible = not esta_aberta
		else:
			visible = not esta_aberta
	else:
		# PONTE: Começa invisível/sem colisão; quando ativada pelo botão, CRIA A PONTE!
		if has_node("CollisionShape2D"):
			$CollisionShape2D.set_deferred("disabled", not esta_aberta)
		
		if tem_sprite:
			visible = true
			if esta_aberta and $AnimatedSprite2D.sprite_frames.has_animation("aberta"):
				$AnimatedSprite2D.play("aberta")
			elif not esta_aberta and $AnimatedSprite2D.sprite_frames.has_animation("fechada"):
				$AnimatedSprite2D.play("fechada")
			else:
				visible = esta_aberta
		else:
			visible = esta_aberta
