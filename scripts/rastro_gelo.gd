extends Node2D

# ============================================================================
# RASTRO DE CHÃO DE GELO (Criado pelo Gatinho de Água em Cubo de Gelo!)
# ============================================================================
# COMO COLOCAR SUA ANIMAÇÃO DO CHÃO DE GELO:
#   1. Abra a cena 'res://prefabs/rastro_gelo.tscn'.
#   2. Clique no nó 'AnimatedSprite2D' -> SpriteFrames:
#        - Coloque os frames do chão congelado na animação "gelo".
#        - (Opcional) Coloque os frames derretendo/sumindo na animação "descongelando".
#   3. Assim que você colocar frames em "gelo", a faixinha azul provisória
#      ('VisualProvisorio') se esconde sozinha!
#   4. O z_index já está configurado em 10 para aparecer EM CIMA do TileMapLayer!
# ============================================================================

@export var duracao : float = 6.0

@onready var anim : AnimatedSprite2D = $AnimatedSprite2D

func _ready() -> void:
	add_to_group("gelo_chao")
	# Garante que o rastro de gelo fique desenhado EM CIMA do TileMapLayer!
	z_index = 10
	
	if anim != null and anim.sprite_frames != null:
		if anim.sprite_frames.has_animation("gelo") and anim.sprite_frames.get_frame_count("gelo") > 0:
			if has_node("VisualProvisorio"):
				$VisualProvisorio.visible = false
			anim.play("gelo")
	
	get_tree().create_timer(duracao).timeout.connect(_ao_terminar_tempo)

func _ao_terminar_tempo() -> void:
	if anim != null and anim.sprite_frames != null:
		if anim.sprite_frames.has_animation("descongelando") and anim.sprite_frames.get_frame_count("descongelando") > 0:
			anim.play("descongelando")
			await anim.animation_finished
	queue_free()
