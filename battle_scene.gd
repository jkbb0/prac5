extends Node2D
@onready var battle_music  = $BattleMusic
@onready var attack_sound  = $AttackSound
@onready var game_over_sound  = $GameOverSound 
@onready var win_sound  = $WinSound
# ============================================================
#  MÁQUINA DE ESTADOS
# ============================================================
enum State {
	PLAYER_TURN,      # Esperando que el jugador elija
	PLAYER_ACTION,    # Ejecutando ataque del jugador
	ENEMY_TURN,       # El enemigo está pensando
	ENEMY_ACTION,     # Ejecutando ataque del enemigo
	RESOLUTION,       # Verificando si alguien ganó
	GAME_OVER         # Fin del juego
}

var current_state: State = State.PLAYER_TURN

# ============================================================
#  ESTADÍSTICAS DE LOS POKÉMON
# ============================================================
var player = {
	"name": "CHARMANDER",
	"hp": 100,
	"max_hp": 100,
	"attack": 20,
	"boosted": false,
	"attacks": [
		{"name": "MAR LLAMAS",  "damage": 20},
		{"name": "PODER SOLAR",      "damage": 15}
	]
}

var enemy = {
	"name": "PIKACHU",
	"hp": 100,
	"max_hp": 100,
	"attack": 18,
	"attacks": [
		{"name": "RAYO",    "damage": 18},
		{"name": "TRUENO",     "damage": 25}
	]
}

# ============================================================
#  REFERENCIAS A LOS NODOS
# ============================================================
@onready var dialog_label     = $UI/DialogLabel
@onready var action_menu      = $UI/ActionMenu
@onready var item_menu        = $UI/ItemMenu
@onready var player_hp_bar    = $UI/PlayerHealthBar
@onready var enemy_hp_bar     = $UI/EnemyHealthBar
@onready var player_name_lbl  = $UI/PlayerName
@onready var enemy_name_lbl   = $UI/EnemyName
@onready var player_sprite    = $PlayerSprite
@onready var enemy_sprite     = $EnemySprite

# ============================================================
#  INICIO
# ============================================================
func _ready():
	# Actualizar nombres
	player_name_lbl.text = player["name"]
	enemy_name_lbl.text  = enemy["name"]
	# Actualizar barras
	update_hp_bars()
	# Empezar en turno del jugador
	set_state(State.PLAYER_TURN)

# ============================================================
#  CAMBIO DE ESTADO
# ============================================================
func set_state(new_state: State):
	current_state = new_state
	match current_state:
		State.PLAYER_TURN:
			dialog_label.text = "¿Qué hará " + player["name"] + "?"
			action_menu.visible = true
			item_menu.visible   = false

		State.PLAYER_ACTION:
			action_menu.visible = false

		State.ENEMY_TURN:
			action_menu.visible = false
			dialog_label.text   = enemy["name"] + " está eligiendo..."
			# Espera 1.5 segundos antes de atacar
			await get_tree().create_timer(1.5).timeout
			enemy_attack()

		State.RESOLUTION:
			check_winner()

		State.GAME_OVER:
			action_menu.visible = false

# ============================================================
#  LÓGICA DE ATAQUE DEL JUGADOR
# ============================================================
func player_attack(attack_index: int):
	set_state(State.PLAYER_ACTION)
	var attack = player["attacks"][attack_index]
	var damage = attack["damage"]

	# Si está boosteado, el daño aumenta 50%
	if player["boosted"]:
		damage = int(damage * 1.5)
		player["boosted"] = false

	enemy["hp"] = max(0, enemy["hp"] - damage)
	update_hp_bars()

	attack_sound.play()
	dialog_label.text = player["name"] + " usó " + attack["name"] + "!\n¡Causó " + str(damage) + " de daño!"

	# Animar sprite del enemigo (shake)
	animate_hit(enemy_sprite)

	await get_tree().create_timer(1.8).timeout
	set_state(State.RESOLUTION)

# ============================================================
#  LÓGICA DE ATAQUE DEL ENEMIGO
# ============================================================
func enemy_attack():
	set_state(State.ENEMY_ACTION)
	var attack = enemy["attacks"][randi() % enemy["attacks"].size()]
	var damage = attack["damage"]

	player["hp"] = max(0, player["hp"] - damage)
	update_hp_bars()
	attack_sound.play()
	dialog_label.text = enemy["name"] + " usó " + attack["name"] + "!\n¡Causó " + str(damage) + " de daño!"

	animate_hit(player_sprite)

	await get_tree().create_timer(1.8).timeout
	
	# Verificar si el jugador murió
	if player["hp"] <= 0:
		set_state(State.RESOLUTION)
	else:
		# ← AQUÍ estaba el bug, faltaba regresar al turno del jugador
		set_state(State.PLAYER_TURN)

# ============================================================
#  ÍTEMS
# ============================================================
func use_potion():
	action_menu.visible = false
	item_menu.visible   = false
	var healed = min(30, player["max_hp"] - player["hp"])
	player["hp"] += healed
	update_hp_bars()
	dialog_label.text = player["name"] + " usó POCIÓN.\n¡Recuperó " + str(healed) + " HP!"
	await get_tree().create_timer(1.8).timeout
	set_state(State.ENEMY_TURN)

func use_boost():
	action_menu.visible = false
	item_menu.visible   = false
	player["boosted"]   = true
	dialog_label.text   = "¡La FUERZA X aumentó el\nataque de " + player["name"] + "!"
	await get_tree().create_timer(1.8).timeout
	set_state(State.ENEMY_TURN)

# ============================================================
#  VERIFICAR GANADOR
# ============================================================
func check_winner():
	if enemy["hp"] <= 0:
		win_sound.play()
		battle_music.stop() 
		dialog_label.text = "¡El " + enemy["name"] + " enemigo\nse debilitó! ¡Ganaste! 🏆"
		enemy_sprite.modulate = Color(0, 0, 0)
		set_state(State.GAME_OVER)
	elif player["hp"] <= 0:
		game_over_sound.play() 
		battle_music.stop() 
		dialog_label.text = player["name"] + " se debilitó...\n¡Perdiste! 💀"
		player_sprite.modulate = Color(0, 0, 0)
		set_state(State.GAME_OVER)
	else:
		set_state(State.ENEMY_TURN)

# ============================================================
#  ACTUALIZAR BARRAS DE VIDA
# ============================================================
func update_hp_bars():
	player_hp_bar.value = (float(player["hp"]) / player["max_hp"]) * 100
	enemy_hp_bar.value  = (float(enemy["hp"])  / enemy["max_hp"])  * 100
	# Cambiar color según HP restante
	if player["hp"] > 50:
		player_hp_bar.modulate = Color("#44ff44")  # verde
	elif player["hp"] > 25:
		player_hp_bar.modulate = Color("#ffff00")  # amarillo
	else:
		player_hp_bar.modulate = Color("#ff4444")  # rojo crítico

	if enemy["hp"] > 50:
		enemy_hp_bar.modulate = Color("#44ff44")
	elif enemy["hp"] > 25:
		enemy_hp_bar.modulate = Color("#ffff00")
	else:
		enemy_hp_bar.modulate = Color("#ff4444")

# ============================================================
#  ANIMACIÓN DE GOLPE (shake simple)
# ============================================================
func animate_hit(sprite: Node2D):
	var original_pos = sprite.position
	for i in range(6):
		sprite.position.x += 8 if i % 2 == 0 else -8
		await get_tree().create_timer(0.05).timeout
	sprite.position = original_pos

# ============================================================
#  HUIR
# ============================================================
func try_run():
	action_menu.visible = false
	dialog_label.text   = "¡Escapaste de la batalla!"
	await get_tree().create_timer(1.5).timeout
	# Aquí podrías cargar otra escena si tienes menú principal
	dialog_label.text = "(Recarga la escena para jugar de nuevo)"


# ============================================================
#  SEÑALES DE LOS BOTONES
# ============================================================

func _on_btn_item_pressed():
	if current_state == State.PLAYER_TURN:
		action_menu.visible = false
		item_menu.visible   = true
		dialog_label.text   = "¿Qué ítem usarás?"

func _on_btn_boost_pressed():
	if current_state == State.PLAYER_TURN:
		use_boost()

func _on_btn_back_pressed():
	if current_state == State.PLAYER_TURN:
		action_menu.visible = true
		item_menu.visible   = false
		dialog_label.text   = "¿Qué hará " + player["name"] + "?"

func _on_btn_run_pressed():
	if current_state == State.PLAYER_TURN:
		try_run()


func _on_btn_attack_1_pressed() -> void:
	if current_state == State.PLAYER_TURN:
		player_attack(0)


func _on_btn_attack_2_pressed() -> void:
	if current_state == State.PLAYER_TURN:
		player_attack(1)


func _on_btn_position_pressed() -> void:
	if current_state == State.PLAYER_TURN:
		use_potion()
