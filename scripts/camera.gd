extends Camera2D

# ============================================================================
# CÂMERA COOPERATIVA INTELIGENTE (Para 2 a 4 Gatinhos em 320x180!)
# ============================================================================
# O que esta câmera faz:
#   1. Roda em _physics_process (CAMERA2D_PROCESS_PHYSICS) em total sincronia
#      com os gatinhos — elimina 100% o aspecto de "gato tremido quando corre"!
#   2. Segue o centro dos gatinhos vivos que AINDA NÃO entraram na casinha.
#      Quando um gato entra na casinha, a câmera para de acompanhá-lo!
#   3. Quando TODOS os gatos entram nas casinhas (`mostrar_todas_casinhas = true`),
#      a câmera mostra TODAS as casinhas e os gatos nelas antes de mudar de cena!
# ============================================================================

@export var suavidade : float = 6.0          # Velocidade com que a câmera acompanha
@export var offset_vertical : float = -16.0  # Olha um pouquinho acima dos pés dos gatinhos
@export var usar_zoom_dinamico : bool = true

const ZOOM_MINIMO : float = 0.65
const ZOOM_MINIMO_CASINHAS : float = 0.28
const ZOOM_MAXIMO : float = 1.0

# Quando true (no fim da fase), a câmera enquadra todas as casinhas e os gatos nelas!
var mostrar_todas_casinhas : bool = false

func _ready() -> void:
	# Centraliza a câmera no meio da tela (evita que anchor_mode = 0 deixe gatos de fora!)
	anchor_mode = Camera2D.ANCHOR_MODE_DRAG_CENTER
	# Sincroniza o movimento da câmera com a física dos gatinhos para não tremer ao correr!
	process_callback = Camera2D.CAMERA2D_PROCESS_PHYSICS
	enabled = true
	make_current()

func _physics_process(delta: float) -> void:
	# MODO FIM DE FASE: Mostra TODAS as casinhas e os gatos nelas antes de mudar de nível!
	if mostrar_todas_casinhas:
		_enquadrar_todas_as_casinhas(delta)
		return

	var min_x : float = 999999.0
	var max_x : float = -999999.0
	var min_y : float = 999999.0
	var max_y : float = -999999.0
	var jogadores_ativos : int = 0
	
	# Acompanha apenas os CharacterBody2D vivos que AINDA NÃO entraram na casinha!
	for p in get_tree().get_nodes_in_group("player"):
		if p is CharacterBody2D and p.get("is_alive") == true and not p.get("na_casinha"):
			var pos : Vector2 = p.global_position
			min_x = minf(min_x, pos.x)
			max_x = maxf(max_x, pos.x)
			min_y = minf(min_y, pos.y)
			max_y = maxf(max_y, pos.y)
			jogadores_ativos += 1
	
	if jogadores_ativos > 0:
		var centro_x : float = (min_x + max_x) * 0.5
		var centro_y : float = (min_y + max_y) * 0.5
		var alvo := Vector2(centro_x, centro_y + offset_vertical)
		
		# Desliza suavemente até o centro da caixa que engloba os gatinhos ativos
		global_position = global_position.lerp(alvo, clampf(suavidade * delta, 0.0, 1.0))
		
		if usar_zoom_dinamico:
			var distancia_x : float = max_x - min_x
			var distancia_y : float = max_y - min_y
			var zoom_x : float = 240.0 / maxf(distancia_x + 60.0, 240.0)
			var zoom_y : float = 135.0 / maxf(distancia_y + 50.0, 135.0)
			var zoom_ideal : float = clampf(minf(zoom_x, zoom_y), ZOOM_MINIMO, ZOOM_MAXIMO)
			zoom = zoom.lerp(Vector2(zoom_ideal, zoom_ideal), clampf(4.0 * delta, 0.0, 1.0))

func _enquadrar_todas_as_casinhas(delta: float) -> void:
	var min_x : float = 999999.0
	var max_x : float = -999999.0
	var min_y : float = 999999.0
	var max_y : float = -999999.0
	var total_alvos : int = 0
	
	# Inclui todas as casinhas da fase e todos os gatinhos nelas!
	for c in get_tree().get_nodes_in_group("camas_final"):
		if c is Node2D:
			var pos : Vector2 = c.global_position
			min_x = minf(min_x, pos.x)
			max_x = maxf(max_x, pos.x)
			min_y = minf(min_y, pos.y)
			max_y = maxf(max_y, pos.y)
			total_alvos += 1
			
	for p in get_tree().get_nodes_in_group("player"):
		if p is CharacterBody2D and p.get("is_alive") == true:
			var pos : Vector2 = p.global_position
			min_x = minf(min_x, pos.x)
			max_x = maxf(max_x, pos.x)
			min_y = minf(min_y, pos.y)
			max_y = maxf(max_y, pos.y)
			total_alvos += 1
	
	if total_alvos > 0:
		var centro := Vector2((min_x + max_x) * 0.5, (min_y + max_y) * 0.5 - 10.0)
		global_position = global_position.lerp(centro, clampf(5.0 * delta, 0.0, 1.0))
		
		var distancia_x : float = max_x - min_x
		var distancia_y : float = max_y - min_y
		var zoom_x : float = 260.0 / maxf(distancia_x + 90.0, 260.0)
		var zoom_y : float = 140.0 / maxf(distancia_y + 70.0, 140.0)
		var zoom_ideal : float = clampf(minf(zoom_x, zoom_y), ZOOM_MINIMO_CASINHAS, ZOOM_MAXIMO)
		zoom = zoom.lerp(Vector2(zoom_ideal, zoom_ideal), clampf(5.0 * delta, 0.0, 1.0))
