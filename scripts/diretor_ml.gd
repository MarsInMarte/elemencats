extends Node

# ============================================================================
# DIRETOR DE MACHINE LEARNING + CONFIGURAÇÃO DE 2 OU 4 JOGADORES
# ============================================================================
# COMO MUDAR ENTRE 2 PLAYERS E 4 PLAYERS:
#   - Opção 1 (No código): Mude 'quantidade_jogadores' abaixo para 2 ou 4.
#   - Opção 2 (Durante o jogo):
#       * Aperte F2 no teclado -> Muda na hora para 2 PLAYERS (só 2 gatos na tela + tecla de mudança!).
#       * Aperte F4 no teclado -> Muda na hora para 4 PLAYERS (4 gatos na tela!).
#
# COMO FUNCIONA O MACHINE LEARNING (Perceptron em Tempo Real):
#   - Roda continuamente desde o segundo 0 da partida (não precisa esperar morrer!).
#   - Coleta entradas (features) do comportamento dos jogadores em tempo real:
#       1. total_mortes   -> Quantas vezes os gatinhos morreram
#       2. total_danos    -> Quantos danos os gatinhos tomaram dos ratinhos
#       3. poderes_usados -> Quantas vezes os jogadores ativaram poderes/combos
#       4. tempo_jogo     -> Tempo decorrido na fase
#
#   - Classificação e Ajuste Dinâmico de Dificuldade (DDA):
#       * "Iniciante" -> Ratinhos mais lentos (0.65x), mais energia (7.0s) e 4 vidas por gatinho!
#       * "Normal"    -> Velocidade padrão (1.0x), energia padrão (5.0s) e 3 vidas por gatinho!
#       * "Avancado"  -> Ratinhos mais rápidos (1.35x), energia 4.5s e 2 vidas por gatinho!
#
#   - Se os jogadores passarem de fase SEM MORRER (total_mortes == 0),
#     o modelo classifica automaticamente como "Avancado"!
# ============================================================================

# MUDE AQUI PARA 2 OU 4 JOGADORES (ou aperte F2 / F4 durante o jogo!):
#   2 = Só 2 gatos na tela (Player 1 troca de elemento no 'Q'/trocar1, Player 2 troca no 'Enter'/trocar2)
#   4 = Os 4 gatos na tela ao mesmo tempo
@export var quantidade_jogadores : int = 4

# --- DADOS COLETADOS DOS JOGADORES (Entradas / Features do Modelo) ---
var total_mortes : int = 0
var total_danos : int = 0
var poderes_usados : int = 0
var tempo_jogo : float = 0.0
var passou_sem_morrer : bool = false

# --- PESOS DO MODELO (Weights & Bias do Perceptron) ---
const PESO_MORTES  : float = -1.2   # Morrer diminui bastante a pontuação
const PESO_DANOS   : float = -0.35  # Tomar dano diminui levemente a pontuação
const PESO_PODERES : float =  0.30  # Usar poderes/combos mostra domínio do jogo
const PESO_TEMPO   : float = -0.01  # Peso leve do tempo
const BIAS         : float =  1.2   # Valor base inicial (começa ativo desde o início!)

# --- SAÍDAS DO MODELO (Ajustes aplicados no jogo em tempo real) ---
var perfil_atual : String = "Normal"
var multiplicador_velocidade_ratos : float = 1.0
var bonus_energia_jogadores : float = 5.0
var vidas_maximas_dificuldade : int = 3 # Normal = 3 danos para morrer!

var timer_avaliacao : float = 0.0

# --- SISTEMA CENTRAL DE ÁUDIO E MÚSICAS (Pasta res://sounds/) ---
var cache_sons : Dictionary = {}
var player_musica : AudioStreamPlayer = null
var musica_atual : String = ""

func carregar_som(nome_arquivo: String) -> AudioStream:
	if nome_arquivo == "":
		return null
	if cache_sons.has(nome_arquivo):
		return cache_sons[nome_arquivo]
	
	var caminhos : Array[String] = []
	if nome_arquivo.begins_with("res://"):
		caminhos.append(nome_arquivo)
	else:
		caminhos.append("res://sounds/" + nome_arquivo)
		caminhos.append("res://Sounds/" + nome_arquivo)
	
	for caminho in caminhos:
		if ResourceLoader.exists(caminho):
			var recurso = load(caminho)
			if recurso is AudioStream:
				cache_sons[nome_arquivo] = recurso
				return recurso
		var caminho_disco : String = ProjectSettings.globalize_path(caminho)
		if FileAccess.file_exists(caminho_disco) and caminho.to_lower().ends_with(".wav"):
			var wav := AudioStreamWAV.load_from_file(caminho_disco)
			if wav != null:
				cache_sons[nome_arquivo] = wav
				return wav
	return null

func tocar_som(nome_arquivo: String, volume_db: float = 0.0) -> void:
	var stream : AudioStream = carregar_som(nome_arquivo)
	if stream == null:
		return
	var player_audio := AudioStreamPlayer.new()
	player_audio.stream = stream
	player_audio.volume_db = volume_db
	add_child(player_audio)
	player_audio.play()
	player_audio.finished.connect(player_audio.queue_free)

func tocar_musica(nome_arquivo: String, volume_db: float = -6.0) -> void:
	if player_musica != null and player_musica.playing and musica_atual == nome_arquivo:
		return
	
	var stream : AudioStream = carregar_som(nome_arquivo)
	if stream == null:
		return
	
	if player_musica == null:
		player_musica = AudioStreamPlayer.new()
		player_musica.name = "PlayerMusica"
		add_child(player_musica)
		player_musica.finished.connect(_on_musica_finished)
	
	musica_atual = nome_arquivo
	player_musica.stream = stream
	player_musica.volume_db = volume_db
	player_musica.play()

func _on_musica_finished() -> void:
	# Garante que a música sempre toque em loop infinito (Menu ou Fase)
	if player_musica != null and player_musica.stream != null:
		player_musica.play()

func tocar_musica_menu(caminho_custom: String = "") -> void:
	var candidatos : Array[String] = [
		caminho_custom,
		"musica_menu.wav",
		"musica_menu.mp3",
		"musica_menu.ogg"
	]
	for c in candidatos:
		if c != "" and carregar_som(c) != null:
			tocar_musica(c, -6.0)
			return

func tocar_musica_fase(caminho_custom: String = "") -> void:
	var candidatos : Array[String] = [
		caminho_custom,
		"musica_fase.wav",
		"musica_fase.mp3",
		"musica_fase.ogg"
	]
	for c in candidatos:
		if c != "" and carregar_som(c) != null:
			tocar_musica(c, -6.0)
			return

func garantir_musica_fase() -> void:
	# Se iniciou a fase direto ou veio do menu, garante que a música da fase esteja tocando
	if player_musica == null or not player_musica.playing or musica_atual.find("menu") != -1:
		tocar_musica_fase()

func _ready() -> void:
	# Avalia já no momento em que o jogo abre (sem precisar esperar a 1ª morte!)
	avaliar_jogadores_ml(true)

func _process(delta: float) -> void:
	# Atalhos rápidos F2 (2 Players = 2 gatos na tela) e F4 (4 Players = 4 gatos na tela)
	if Input.is_key_pressed(KEY_F2) and quantidade_jogadores != 2:
		definir_quantidade_jogadores(2)
	elif Input.is_key_pressed(KEY_F4) and quantidade_jogadores != 4:
		definir_quantidade_jogadores(4)

	tempo_jogo += delta
	timer_avaliacao += delta
	
	# A cada 3 segundos, o modelo avalia a partida desde o início!
	if timer_avaliacao >= 3.0:
		timer_avaliacao = 0.0
		avaliar_jogadores_ml()

func definir_quantidade_jogadores(qtd: int) -> void:
	quantidade_jogadores = qtd
	print("==========================================================")
	print("[Modo de Jogo] Alterado para ", quantidade_jogadores, " JOGADORES (", quantidade_jogadores, " gatos na tela)!")
	if quantidade_jogadores == 2:
		print(" -> Jogador 1 muda de elemento na tecla 'Q' (ação trocar1)")
		print(" -> Jogador 2 muda de elemento na tecla 'Enter' (ação trocar2)")
	print("==========================================================")
	get_tree().reload_current_scene()

# Chamada pelo player.gd toda vez que um gatinho usa poder ou combo
func registrar_poder() -> void:
	poderes_usados += 1
	avaliar_jogadores_ml()

# Chamada pelo player.gd toda vez que um gatinho leva 1 dano
func registrar_dano() -> void:
	total_danos += 1
	avaliar_jogadores_ml()

# Chamada pelo player.gd toda vez que um gatinho perde todas as vidas e morre
func registrar_morte() -> void:
	total_mortes += 1
	passou_sem_morrer = false
	avaliar_jogadores_ml(true)

# Chamada pelas camas (flag.gd) quando os gatinhos concluem a fase!
func registrar_vitoria_fase() -> void:
	if total_mortes == 0:
		passou_sem_morrer = true
		perfil_atual = "Avancado"
		multiplicador_velocidade_ratos = 1.35
		bonus_energia_jogadores = 4.5
		vidas_maximas_dificuldade = 2
		print("[ML Diretor] Fase concluída SEM MORRER! Jogadores promovidos para: Avancado!")
	else:
		avaliar_jogadores_ml(true)

func avaliar_jogadores_ml(forcar_log : bool = false) -> void:
	# 1. SOMA PONDERADA DO PERCEPTRON
	var z : float = (total_mortes * PESO_MORTES) \
		+ (total_danos * PESO_DANOS) \
		+ (poderes_usados * PESO_PODERES) \
		+ (tempo_jogo * PESO_TEMPO) \
		+ BIAS
	
	if passou_sem_morrer and total_mortes == 0:
		z = max(z, 2.5)
	
	# 2. FUNÇÃO DE ATIVAÇÃO (Classificação em 3 faixas)
	var novo_perfil : String = "Normal"
	if z < -0.4:
		novo_perfil = "Iniciante"
		multiplicador_velocidade_ratos = 0.65
		bonus_energia_jogadores = 7.0
		vidas_maximas_dificuldade = 4
	elif z >= 2.0:
		novo_perfil = "Avancado"
		multiplicador_velocidade_ratos = 1.35
		bonus_energia_jogadores = 4.5
		vidas_maximas_dificuldade = 2
	else:
		novo_perfil = "Normal"
		multiplicador_velocidade_ratos = 1.0
		bonus_energia_jogadores = 5.0
		vidas_maximas_dificuldade = 3
	
	var mudou : bool = (novo_perfil != perfil_atual)
	perfil_atual = novo_perfil
	
	if mudou or forcar_log:
		print("[ML Diretor] Perfil: ", perfil_atual, " | Score z = ", snapped(z, 0.01), " | Vidas = ", vidas_maximas_dificuldade, " | Mortes = ", total_mortes, " | Poderes = ", poderes_usados)
	
	for p in get_tree().get_nodes_in_group("player"):
		if p is CharacterBody2D:
			if "tempo_maximo" in p:
				p.tempo_maximo = bonus_energia_jogadores
			if "atualizar_vidas_dificuldade" in p:
				p.atualizar_vidas_dificuldade(vidas_maximas_dificuldade)
