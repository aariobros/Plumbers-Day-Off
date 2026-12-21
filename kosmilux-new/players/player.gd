extends CharacterBody2D

#region ---------- signals ----------
signal health_changed(current_health: int)
signal player_died
signal player_respawned
#endregion

#region ---------- checkpoints ----------
var checkpoint_position: Vector2
#endregion

#region ---------- health ----------
@export var MAX_HEALTH := 8
var current_health := 8
var health_regen_accumulator := 0.0
var invincible_timer := 0.0
var is_dead := false
#endregion

#region ---------- movement tuning ----------
@export_category("Horizontal")
@export var WALK_SPEED := 180.0
@export var TOP_SPEED := 360.0
@export var SPEED_LIMIT := 960.0


@export_group("accels - drags")
@export var ACCEL := 168.75
@export var DECEL := 1800.0
@export var DECEL_OVER_TIME := 1.7
@export var FRICTION := 168.75
@export var AIR_ACCEL := 337.5
@export var AIR_DRAG := 300.0
@export var AIR_DECEL := 1400.0
@export var AIR_DECEL_OVER_TIME := 2.0


@export_group("Water")
@export var WATER_SPEED := 300.0
@export var WATER_ACCEL := 100.0

@export_group("Vertical")
@export var JUMP_VELOCITY := -390.0
@export var JUMP_RELEASE_VELOCITY := -240.0
@export var GRAVITY := 787.5
@export var MAX_FALL := 960.0
#@export var AIR_DRAG := 0.96875

@export_subgroup("Wall jump and slide")
@export var WALL_SLIDE_SPEED := 170.0
@export var WALL_SLIDE_accel := 1.0
@export var WALL_JUMP_PUSH := Vector2(340.0, -448.0)
@export var WALL_RUN_ANGLE_TOLERANCE_DEG := 3.0
@export var WALL_RUN_PARALLEL_TOLERANCE_DEG := 5.0

@export_subgroup("Water")
@export var WATER_GRAVITY := 225.0
@export var WATER_BRESTSTROKE_FORCE := -180.0
@export var WATER_DRAG := 2.0

@export_group("Moves")
@export_subgroup("Dash (ground)")
@export var DASH_SPEED := 600.0
@export var DASH_DURATION := 0.25
@export var DASH_COOLDOWN := 0.3
@export var DASH_EXIT_SPEED := 420.0

@export_subgroup("Drift")
@export var DRIFT_MIN_SPEED := 340.0
@export var DRIFT_TURN_ACCEL := 800.0
@export var DRIFT_EXIT_SPEED := 120.0
@export var DRIFT_EXIT_BOOST := 1.15

@export_subgroup("Dive (air dash)")
@export var DIVE_SPEED := 600.0
# These durations are seconds, not physics-frame counts.
@export var Dive_buffer_time := 5.0 / 60.0
@export var Dive_duration_time := 14.0 / 60.0
@export var wall_extension_duration := 5.0 / 60.0

@export_subgroup("Backflip")
@export var Backflip_vel := 600.0
@export var Backflip_height := -413.0
@export var Backflip_duration := 10.0 / 60.0

@export_subgroup("Ledge grab")
@export var ledge_exit_vel := 100.0
@export var perfect_ledge_exit_window := 5.0 / 60.0
@export var ledge_jump_buffer_duration := 5.0 / 60.0
@export var ledge_up_pull := 180.0
@export var ledge_pull_buffer_duration := 20.0 / 60.0

@export_group("Damage")
@export var KNOCKBACK_FORCE := 260.0
@export var KNOCKBACK_UP_FORCE := -126.0
@export var DEATH_UPWARD_VELOCITY := -500.0
@export var DEATH_GRAVITY := 2600.0
@export var DEATH_Z_INDEX := 1000
var original_z_index := 0
#endregion

#region ---------- states ----------
enum State {
	GROUND,
	AIR,
	SKID,
	WALL,
	DIVE,
	GP_STALL,
	GP_FALL,
	BONK,
	CROUCH,
	DEATH,
	LEDGE_GRAB,
	LEDGE_JUMP,
	LEDGE_PULL,
	BACKFLIP,
	WATER,
	DRIFT,
	DASH
}
#endregion

#region ---------- runtime ----------
var current_state: State = State.GROUND
var facing := 1
var jump_count := 0
var state_timer := 0.0
var triple_jump_timer := 0.0
var jump_buffer_timer := 0.0
var coyote_timer := 0.0
var wall_jump_lockout := 0.0
var is_side_flipping := false
var is_jumping := false
var wall_grace_timer := 0.0
var last_wall_normal := Vector2.ZERO

# Set when jumping from a qualifying diagonal running surface.
var wall_run_jump_pending := false
var wall_run_jump_normal := Vector2.ZERO

var dash_timer := 0.0
var dash_cooldown_timer := 0.0
var drift_dir := 1

var dive_buffer_timer := 0.0
var dive_dir := Vector2.ZERO
var dive_duration_timer := 0.0
var wall_extension_timer := 0.0

var backflip_timer := 0.0

var ledge_exit_rotation := 0.0
var ledge_lock := false
var perfect_exit_speed := 0.0
var perfect_ledge_exit_timer := 0.0
var ledge_jump_buffer_timer := 0.0
var ledge_pull_buffer_timer := 0.0

var Gvelocity := Vector2.ZERO
var slopeangle := 0.0
var ground_lock_timer := 0.0
var in_water := false

var original_collision_layer := 1
var original_collision_mask := 1

var drift_vel_storage := 0.0

#endregion

@onready var camera: Camera2D = $Camera2D
@onready var sprite: AnimatedSprite2D = $AnimatedSprite2D
@onready var wall_check_left: RayCast2D = $CollisionShape2D/wall_check_left
@onready var wall_check_right: RayCast2D = $CollisionShape2D/wall_check_right
@onready var slopecast_r: RayCast2D = $CollisionShape2D/SlopecastR
@onready var slopecast_l: RayCast2D = $CollisionShape2D/SlopecastL
@onready var dwall_check_left: RayCast2D = $CollisionShape2D/Dwall_check_left
@onready var dwall_check_right: RayCast2D = $CollisionShape2D/Dwall_check_right
@onready var Player_collision: CollisionShape2D = $CollisionShape2D

#region ---------- animation and vfx ----------
@export_group("Animations and VFX")
@export_subgroup("Rotations")
@export var Backflip_rotation := -1000.0
@export var perfect_ledge_exit_rotation := 2300.0
#endregion

#region ---------- sonic physics ----------
@export_group("Sonic physics")
@export var TIME_SCALE := 1.0
@export var minimum_anckor_speed := 150.0
@export var vertical_slope_exit_boost := 1.5
@export var SLOPE_FACTOR := 450.0
@export var GROUND_LOCK_TIME := 0.5

@export_subgroup("Adhesion")
@export var ADHESION_SNAP_LENGTH := 16.0
@export var ADHESION_PUSH := 120.0
@export var AIR_SNAP_LENGTH := 1.0
@export var SLIP_DETACH_ANGLE := 100.0
@export var surface_max_angle_deg := 0.0
#endregion


func _ready() -> void:
	checkpoint_position = global_position
	current_health = MAX_HEALTH

	original_collision_layer = collision_layer
	original_collision_mask = collision_mask
	original_z_index = z_index

	# Keep the normal 45-degree floor limit unless explicitly overridden.
	floor_max_angle = deg_to_rad(45.0)
	if surface_max_angle_deg > 0.0:
		floor_max_angle = deg_to_rad(minf(surface_max_angle_deg, 180.0))

	_apply_time_scale(TIME_SCALE)

	backflip_timer = Backflip_duration
	dive_duration_timer = Dive_duration_time
	perfect_ledge_exit_timer = perfect_ledge_exit_window
	ledge_jump_buffer_timer = ledge_jump_buffer_duration
	ledge_pull_buffer_timer = ledge_pull_buffer_duration

	health_changed.emit(current_health)


#region ---------- time scale ----------
func _apply_time_scale(k: float) -> void:
	if k <= 0.0 or is_equal_approx(k, 1.0):
		return

	var k2 := k * k

	# Speeds.
	WALK_SPEED *= k
	TOP_SPEED *= k
	SPEED_LIMIT *= k
	WATER_SPEED *= k
	JUMP_VELOCITY *= k
	JUMP_RELEASE_VELOCITY *= k
	MAX_FALL *= k
	WALL_SLIDE_SPEED *= k
	WALL_JUMP_PUSH *= k
	WATER_BRESTSTROKE_FORCE *= k
	DASH_SPEED *= k
	DASH_EXIT_SPEED *= k
	DIVE_SPEED *= k
	
	DRIFT_MIN_SPEED *= k
	DRIFT_EXIT_SPEED *= k
	Backflip_vel *= k
	Backflip_height *= k
	ledge_exit_vel *= k
	ledge_up_pull *= k
	minimum_anckor_speed *= k
	ADHESION_PUSH *= k
	KNOCKBACK_FORCE *= k
	KNOCKBACK_UP_FORCE *= k

	# Accelerations.
	ACCEL *= k2
	DECEL *= k2
	FRICTION *= k2
	AIR_ACCEL *= k2
	WATER_ACCEL *= k2
	GRAVITY *= k2
	WATER_GRAVITY *= k2
	SLOPE_FACTOR *= k2
	DRIFT_TURN_ACCEL *= k2
	WALL_SLIDE_accel *= k2

	# Rates.
	WATER_DRAG *= k

	# Durations.
	DASH_DURATION /= k
	DASH_COOLDOWN /= k
	GROUND_LOCK_TIME /= k
	Dive_buffer_time /= k
	Dive_duration_time /= k
	wall_extension_duration /= k
	Backflip_duration /= k
	perfect_ledge_exit_window /= k
	ledge_jump_buffer_duration /= k
	ledge_pull_buffer_duration /= k
#endregion


#region ---------- checkpoints ----------
func set_checkpoint(pos: Vector2) -> void:
	checkpoint_position = pos
#endregion


#region ---------- damage ----------
func take_damage(amount: int, source_pos: Vector2 = Vector2.ZERO) -> void:
	if is_dead or invincible_timer > 0.0 or amount <= 0:
		return

	current_health = maxi(current_health - amount, 0)
	health_regen_accumulator = 0.0
	health_changed.emit(current_health)

	var effective_source := global_position if source_pos == Vector2.ZERO else source_pos
	var dir := signf(global_position.x - effective_source.x)
	if dir == 0.0:
		dir = -float(facing)

	velocity = Vector2(dir * KNOCKBACK_FORCE, KNOCKBACK_UP_FORCE)
	facing = int(signf(velocity.x))
	invincible_timer = 0.5
	_change_state(State.BONK)

	if is_instance_valid(sprite):
		sprite.modulate = Color(1.0, 0.5, 0.5)

	await get_tree().create_timer(0.15).timeout

	if not is_instance_valid(sprite):
		return

	sprite.modulate = Color.WHITE
	_play_anim(&"hurt", &"bonk")

	if current_health <= 0:
		_die()
#endregion


#region ---------- death ----------
func _die() -> void:
	if is_dead:
		return

	current_health = 0
	health_changed.emit(current_health)
	is_dead = true

	GameManager.death_count += 1
	GameManager.respawn_position = checkpoint_position

	if get_tree().current_scene != null:
		GameManager.level_scene_path = get_tree().current_scene.scene_file_path

	velocity = Vector2(0.0, DEATH_UPWARD_VELOCITY)
	_change_state(State.DEATH)

	set_collision_layer(0)
	set_collision_mask(0)
	z_index = DEATH_Z_INDEX
	_play_anim(&"die", &"fall")

	player_died.emit()
#endregion


#region ---------- respawn ----------
func _get_respawned() -> void:
	is_dead = false
	current_health = MAX_HEALTH
	health_regen_accumulator = 0.0
	global_position = checkpoint_position
	velocity = Vector2.ZERO
	Gvelocity = Vector2.ZERO

	ground_lock_timer = 0.0
	dash_cooldown_timer = 0.0
	wall_jump_lockout = 0.0
	wall_grace_timer = 0.0
	jump_buffer_timer = 0.0
	coyote_timer = 0.0
	wall_extension_timer = 0.0
	wall_run_jump_pending = false
	ledge_lock = false

	set_collision_layer(original_collision_layer)
	set_collision_mask(original_collision_mask)
	z_index = original_z_index

	_change_state(State.GROUND)
	health_changed.emit(current_health)
	player_respawned.emit()
#endregion


#region ---------- physics ----------
func _physics_process(delta: float) -> void:
	if is_dead and current_state == State.DEATH:
		velocity.y += DEATH_GRAVITY * delta
		move_and_slide()

		if global_position.y > get_viewport_rect().size.y + 200.0:
			_get_respawned()
		return

	_update_timers(delta)

	if (
		current_health < MAX_HEALTH
		and invincible_timer <= 0.0
		and is_on_floor()
	):
		health_regen_accumulator += delta * 0.5
		if health_regen_accumulator >= 1.0:
			var healed := int(health_regen_accumulator)
			current_health = mini(current_health + healed, MAX_HEALTH)
			health_regen_accumulator -= float(healed)
			health_changed.emit(current_health)

	_update_wall_contact(delta)

	# Apply gravity in the air. Surface, dash, drift, and special fall states
	# have their own movement handling.
	if not is_on_floor() and current_state not in [
		State.DIVE,
		State.GP_STALL,
		State.GP_FALL,
		State.WALL,
		State.GROUND,
		State.DRIFT,
		State.DASH,
		State.LEDGE_GRAB
	]:
		var gravity := WATER_GRAVITY if in_water else GRAVITY
		velocity.y += gravity * delta if velocity.y < MAX_FALL else MAX_FALL

	match current_state:
		State.GROUND:
			_state_ground(delta)
		State.AIR:
			_state_air(delta)
		State.DRIFT:
			_state_drift(delta)
		State.DASH:
			_state_dash(delta)
		State.DIVE:
			_state_dive(delta)
		State.WALL:
			_state_wall(delta)
		State.GP_STALL:
			_state_gp_stall(delta)
		State.GP_FALL:
			_state_gp_fall(delta)
		State.CROUCH:
			_state_crouch(delta)
		State.BONK:
			_state_bonk(delta)
		State.BACKFLIP:
			_state_backflip(delta)
		State.LEDGE_GRAB:
			_state_ledge_grab(delta)
		State.LEDGE_JUMP:
			_state_ledge_jump(delta)
		State.LEDGE_PULL:
			_state_ledge_pull(delta)
		State.WATER:
			_state_water_swimming(delta)

	# Variable jump height.
	if (
		is_jumping
		and current_state in [State.AIR]
		and Input.is_action_just_released("jump")
		and velocity.y < JUMP_RELEASE_VELOCITY
	):
		velocity.y = JUMP_RELEASE_VELOCITY
	
#region apply sonic physics ---------------------------------------------------------------------------------------------------
	if current_state in [State.GROUND, State.DRIFT, State.DIVE]:
		_apply_surface_velocity()

#endregion  ------------------------------------------------------------------------------------------------------------------------


	if in_water and not _is_surface_state(current_state):
		_apply_water_drag(delta)

	if _is_surface_state(current_state):
		floor_snap_length = ADHESION_SNAP_LENGTH + absf(Gvelocity.x) * delta
	else:
		floor_snap_length = AIR_SNAP_LENGTH

	var incoming_velocity := velocity
	move_and_slide()
	_handle_landings()
	_stop_on_wall_impact(incoming_velocity)
	_animate(delta)
#endregion


#region ---------- states ----------
func _state_ground(delta: float) -> void:
	
	if not _try_stick() or  ground_lock_timer > 0.0 and abs(sprite.rotation_degrees) > 89:
		_detach_from_ground()
		return

	_handle_player_rotation()

	var move := Input.get_axis("left", "right")
	var floor_normal := get_floor_normal()
	var tangent := Vector2(-floor_normal.y, floor_normal.x)
	slopeangle = tangent.angle()

	var water_mult := 2.0 if in_water else 1.0
	var top_speed := TOP_SPEED / water_mult

	Gvelocity.x += SLOPE_FACTOR * tangent.y * delta

	if move != 0.0:
		var dir := signf(move)

		if Gvelocity.x != 0.0 and sign(Gvelocity.x) != dir:
			print("vel ", Gvelocity.x, " dir ", dir, " accel ", )
			if absf(Gvelocity.x) >= DRIFT_MIN_SPEED and not in_water:
				drift_dir = int(dir)
				facing = drift_dir
				drift_vel_storage = abs(Gvelocity.x)
				_change_state(State.DRIFT)
				print("drift")
				return

			Gvelocity.x = move_toward(Gvelocity.x, TOP_SPEED  * dir, (DECEL )* delta * DECEL_OVER_TIME)
			#if signf(Gvelocity.x) == dir:
				#Gvelocity.x = dir * 30.0
			#if absf(Gvelocity.x) < 240.0:
				#facing = int(dir)
		else:
			facing = int(dir)
			if abs(Gvelocity.x) < top_speed:
				Gvelocity.x = move_toward(Gvelocity.x, TOP_SPEED * move, _get_accel() * delta)
			#print(TOP_SPEED, move)
	else:
		Gvelocity.x = move_toward(
			Gvelocity.x,
			0.0,
			(FRICTION / water_mult) * delta
		)

	Gvelocity.x = clampf(Gvelocity.x, -SPEED_LIMIT, SPEED_LIMIT)

	if Input.is_action_pressed("down"):
		_change_state(State.CROUCH)
		return

	if Input.is_action_just_pressed("dive") and dash_cooldown_timer <= 0.0:
		Gvelocity.x = facing * minf(maxf(absf(Gvelocity.x), DASH_SPEED), SPEED_LIMIT)
		_change_state(State.DASH)
		return

	if jump_buffer_timer > 0.0:
		_perform_jump(false)
		return

	var rotation_degrees := absf(rad_to_deg(wrapf(Player_collision.rotation, -PI, PI)))
	if rotation_degrees > 45.0 and absf(Gvelocity.x) < minimum_anckor_speed:
		ground_lock_timer = GROUND_LOCK_TIME
		if rotation_degrees >= SLIP_DETACH_ANGLE:
			_detach_from_ground()
			return

	#print(Gvelocity.x, " gvel")


func _state_drift(delta: float) -> void:
	if not _try_stick():
		_detach_from_ground()
		return

	_handle_player_rotation()

	var move := Input.get_axis("left", "right")
	var floor_normal := get_floor_normal()
	var tangent := Vector2(-floor_normal.y, floor_normal.x)
	facing = drift_dir

	if signf(move) != float(drift_dir):
		_change_state(State.GROUND)
		return

	Gvelocity.x += SLOPE_FACTOR * tangent.y * get_physics_process_delta_time()
	Gvelocity.x = move_toward(Gvelocity.x, TOP_SPEED  * drift_dir, (DRIFT_TURN_ACCEL )* delta * DECEL_OVER_TIME)
	Gvelocity.x = clampf(Gvelocity.x, -SPEED_LIMIT, SPEED_LIMIT)

	if Gvelocity.x * drift_dir >= DRIFT_EXIT_SPEED:
		Gvelocity.x = drift_dir * drift_vel_storage
		print("drift exit")
		_change_state(State.GROUND)
		return

	if jump_buffer_timer > 0.0:
		_perform_jump(false)
		return

	#_apply_surface_velocity()


func _state_dash(delta: float) -> void:
	if not _try_stick():
		_detach_from_ground()
		return

	_handle_player_rotation()
	dash_timer -= delta
	Gvelocity.x = facing * minf(maxf(absf(Gvelocity.x), DASH_SPEED), SPEED_LIMIT)

	if jump_buffer_timer > 0.0:
		_perform_jump(false)
		return

	if dash_timer <= 0.0:
		Gvelocity.x = facing * minf(absf(Gvelocity.x), DASH_EXIT_SPEED)
		dash_cooldown_timer = DASH_COOLDOWN
		_change_state(State.GROUND)
		return

	#_apply_surface_velocity()


func _state_air(delta: float) -> void:
	var move := Input.get_axis("left", "right")

	if in_water:
		_change_state(State.WATER)
		return

	if wall_grace_timer > 0.0 and wall_jump_lockout <= 0.0:
		if last_wall_normal.x != 0.0:
			if not _has_wall_contact() and velocity.y > -100.0:
				_change_state(State.LEDGE_GRAB)
			else:
				_change_state(State.WALL)
			return

	if move * velocity.x < 0:
		velocity.x = move_toward(velocity.x, TOP_SPEED  * move, (AIR_DECEL )* delta * AIR_DECEL_OVER_TIME)
	else:
		
		velocity.x = move_toward(
				velocity.x,
				move * TOP_SPEED,
				_get_accel() * delta
			)

	#if velocity.y < 0.0 and velocity.y > JUMP_RELEASE_VELOCITY:
		#velocity.x *= pow(AIR_DRAG, delta * 60.0 * TIME_SCALE)

	if Input.is_action_just_pressed("dive"):
		_change_state(State.DIVE)

	if absf(velocity.x) > 300.0:
		perfect_exit_speed = velocity.x

var initial_burst : bool = false
func _state_dive(_delta: float) -> void:
	if dive_buffer_timer > 0.0:
		initial_burst = false
		velocity = velocity.move_toward(
			Vector2.ZERO,
			2.0 * get_physics_process_delta_time()
		)
		dive_dir = Vector2(
			sign(Input.get_axis("left", "right")),
			sign(Input.get_axis("up", "down"))
		)
		return

	if dive_dir == Vector2.ZERO:
		dive_dir.x = float(facing)

	if dive_dir.y < 0.0:
		wall_extension_timer = wall_extension_duration

	if initial_burst != true:
#region additive or applicative dash push -----------------------------------------------------------------------------
		var dash_dir := dive_dir.normalized()
		

		
		if sign(velocity.x) + dash_dir.x == 0:
			velocity.x = dash_dir.x * DIVE_SPEED

		else:
			velocity.x += dash_dir.x * DIVE_SPEED

		if sign(velocity.y) + dash_dir.y == 0:
			velocity.y = dash_dir.y * DIVE_SPEED
		else:
			velocity.y += dash_dir.y * DIVE_SPEED


#endregion
		initial_burst = false




	if is_on_wall():
		_change_state(State.WALL)
		return

	if is_on_floor():
		_change_state(State.GROUND)
		return

	if dive_duration_timer > 0.0:
		return

	_change_state(State.AIR)


func _state_wall(delta: float) -> void:
	var bellow_ledge := bool(int(wall_check_left.is_colliding())+ int(wall_check_right.is_colliding()))
	var wall_dir := _get_wall_direction()
	var move := Input.get_axis("left", "right")
	var norm := last_wall_normal.normalized()
	
	if norm == Vector2.ZERO or (
		not _has_wall_contact()
	):
		_change_state(State.AIR)
		return

	if Input.is_action_just_pressed("dive"):
		_change_state(State.DIVE)
		return

	facing = int(signf(-norm.x))

	# Only slide while actually touching a wall. Grace time allows a buffered
	# wall jump, but should not keep the player floating beside the wall.
	if _has_wall_contact():
		if velocity.y < 0:
			velocity.y += GRAVITY * delta /2
		velocity.y = move_toward(
			velocity.y,
			WALL_SLIDE_SPEED,
			WALL_SLIDE_accel  * delta
		)

		if not bellow_ledge and velocity.y > -100.0:
			_change_state(State.LEDGE_GRAB)
			print("ledgers")
			return

	# Never add horizontal velocity into the wall.
	velocity.x = 0.0

	if jump_buffer_timer > 0.0:
		var jump_y := WALL_JUMP_PUSH.y
		if wall_extension_timer > 0.0:
			jump_y *= 1.25

		velocity.x = norm.x * WALL_JUMP_PUSH.x
		if velocity.y < 0:
			velocity.y += jump_y
		else:
			velocity.y = jump_y


		facing = int(signf(velocity.x))
		wall_jump_lockout = 0.2
		jump_buffer_timer = 0.0
		wall_grace_timer = 0.0
		_change_state(State.AIR)
		return

	# A wall_dir of +1 means the wall is on the left; -1 means it is on
	# the right. Input in that direction moves away from the wall.
	if is_on_floor() or wall_grace_timer <= 0.0 or move + wall_dir == 0:
		_change_state(State.AIR)
		velocity.x = WALK_SPEED * move

	if perfect_exit_speed != 0.0:
		_handle_perfect_ledge_exit_speed()


func _state_crouch(delta: float) -> void:
	Gvelocity.x = move_toward(velocity.x, 0.0, FRICTION * delta)

	if Input.is_action_just_released("down"):
		_change_state(State.GROUND)
		return

	if jump_buffer_timer > 0.0 and absf(velocity.x) < 300.0:
		velocity.y = Backflip_height
		jump_buffer_timer = 0.0
		_change_state(State.BACKFLIP)


func _state_gp_stall(_delta: float) -> void:
	velocity = Vector2.ZERO
	if state_timer <= 0.0:
		_change_state(State.GP_FALL)


func _state_gp_fall(delta: float) -> void:
	velocity.y = move_toward(velocity.y, 1800.0, 19200.0 * delta)
	if is_on_floor():
		_change_state(State.GROUND)





func _state_bonk(delta: float) -> void:
	velocity.x = move_toward(velocity.x, 0.0, FRICTION * 3.0 * delta)

	var move := Input.get_axis("left", "right")
	velocity.x = move_toward(
		velocity.x,
		move * TOP_SPEED,
		AIR_ACCEL * 0.3 * delta
	)

	if is_on_floor() and absf(velocity.x) < 40.0:
		_change_state(State.GROUND)


func _state_backflip(_delta: float) -> void:
	if is_instance_valid(camera) and camera.has_method("trigger_shake"):
		camera.call("trigger_shake")

	if backflip_timer > 0.0 and not is_on_wall() and not is_on_floor():
		velocity.x = Backflip_vel * -facing
		return

	backflip_timer = Backflip_duration
	if is_on_wall():
		_change_state(State.WALL)
	elif is_on_floor():
		_change_state(State.GROUND)
	else:
		_change_state(State.AIR)


func _state_ledge_grab(_delta: float) -> void:
	var bellow_ledge := bool(int(wall_check_left.is_colliding())+ int(wall_check_right.is_colliding()))
	var wall_dir := _get_wall_direction()
	var move := Input.get_axis("left", "right")
	print("ledging")
	if not _has_wall_contact() and wall_grace_timer <= 0.0:
		ledge_lock = false
		_change_state(State.AIR)
		return

	#if ledge_lock: 
	velocity = Vector2.ZERO

	facing = int(signf(-last_wall_normal.x))

	if velocity.y > -100.0 and bellow_ledge:
		if ledge_lock == false:
			#global_position.y -= 15.0
			ledge_lock = true
		else:
			_change_state(State.WALL)
			print("wallers")
			return

	if move != 0.0 and signf(move) == signf(last_wall_normal.x):
		print("airrers")
		_change_state(State.AIR)
		facing = int(signf(move))
		velocity.x = WALK_SPEED * move
		return

	if (
		ledge_pull_buffer_timer <= 0.0
		and move != 0.0
		and signf(move) == signf(-last_wall_normal.x)
	):
		velocity.y = ledge_up_pull
		print("pullers")
		_change_state(State.LEDGE_PULL)
		return

	if jump_buffer_timer > 0.0:
		velocity.y = JUMP_VELOCITY * 0.9
		jump_buffer_timer = 0.0
		velocity.x = last_wall_normal.x * ledge_exit_vel
		_change_state(State.LEDGE_JUMP)
		print("jumpers")
		return

	if is_on_floor():
		print("floores")
		_change_state(State.GROUND)
		return

	if perfect_exit_speed != 0.0:
		_handle_perfect_ledge_exit_speed()


func _state_ledge_jump(_delta: float) -> void:
	var blocked := dwall_check_left.is_colliding() or dwall_check_right.is_colliding()

	if absf(perfect_exit_speed) > ledge_exit_vel:
		ledge_exit_rotation = perfect_ledge_exit_rotation
	else:
		ledge_exit_rotation = 0.0

	ledge_jump_buffer_timer = maxf(
		ledge_jump_buffer_timer - get_physics_process_delta_time(),
		0.0
	)

	if not blocked and not is_on_wall():
		if absf(perfect_exit_speed) > ledge_exit_vel:
			velocity.x = perfect_exit_speed
			perfect_ledge_exit_timer = perfect_ledge_exit_window
		else:
			velocity.x = ledge_exit_vel * -last_wall_normal.x

		if ledge_jump_buffer_timer <= 0.0:
			_change_state(State.AIR)

	if is_on_wall() and ledge_jump_buffer_timer < ledge_jump_buffer_duration:
		_change_state(State.WALL)


func _state_ledge_pull(_delta: float) -> void:
	var blocked := dwall_check_left.is_colliding() or dwall_check_right.is_colliding()
	velocity.y = ledge_up_pull

	if not blocked and not is_on_wall():
		velocity.x = ledge_exit_vel * 0.5 * facing
		velocity.y = 0.0
		_change_state(State.GROUND)


func _state_water_swimming(delta: float) -> void:
	var move := Input.get_axis("left", "right")

	if is_on_floor():
		_change_state(State.GROUND)
		return

	velocity.x = move_toward(
		velocity.x,
		WATER_SPEED * move,
		WATER_ACCEL * delta
	)

	if Input.is_action_just_pressed("jump"):
		velocity.y = WATER_BRESTSTROKE_FORCE

	if not in_water:
		_change_state(State.AIR)
#endregion


#region ---------- helpers ----------
func _is_surface_state(s: State) -> bool:
	
	return s == State.GROUND or s == State.DRIFT or s == State.DASH


func _try_stick() -> bool:
	if is_on_floor():
		return true

	apply_floor_snap()
	return is_on_floor()


func _apply_surface_velocity() -> void:
	
	velocity = Vector2(Gvelocity.x, Gvelocity.y).rotated(Player_collision.rotation)


func _play_anim(anim: StringName, fallback: StringName) -> void:
	if sprite.sprite_frames == null:
		return

	if sprite.sprite_frames.has_animation(anim):
		sprite.play(anim)
	elif sprite.sprite_frames.has_animation(fallback):
		sprite.play(fallback)


func _apply_water_drag(delta: float) -> void:
	if velocity.y > 0.0:
		velocity.y *= exp(-WATER_DRAG * delta)


func _detach_from_ground() -> void:
	var degrees := absf(rad_to_deg(wrapf(Player_collision.rotation, -PI, PI)))
	if degrees >= 80.0 and degrees <= 90.0:
		velocity.y *= vertical_slope_exit_boost

	_change_state(State.AIR)


func _has_wall_contact() -> bool:
	return is_on_wall() or wall_check_left.is_colliding() or wall_check_right.is_colliding()


func _get_wall_direction() -> int:
	var left_hit := wall_check_left.is_colliding()
	var right_hit := wall_check_right.is_colliding()

	if left_hit and not right_hit:
		return 1
	if right_hit and not left_hit:
		return -1

	if is_on_wall():
		var normal := get_wall_normal()
		if absf(normal.x) > 0.01:
			return int(signf(normal.x))

	if last_wall_normal.x != 0.0:
		return int(signf(last_wall_normal.x))

	return 0


# Remove only velocity directed into the wall. Keeping the tangential component
# avoids unexpectedly cancelling falling or sliding motion.
func _stop_on_wall_impact(incoming_velocity: Vector2) -> void:
	if not is_on_wall():
		return

	var wall_normal := get_wall_normal()
	if incoming_velocity.dot(wall_normal) < 0.0:
		velocity = velocity.slide(wall_normal)
		Gvelocity = Vector2.ZERO
		wall_run_jump_pending = false


func _is_wall_run_surface(normal: Vector2) -> bool:
	var tangent := Vector2(-normal.y, normal.x)
	var angle := wrapf(tangent.angle(), 0.0, TAU)
	var tolerance := deg_to_rad(WALL_RUN_ANGLE_TOLERANCE_DEG)

	var target_45 := PI / 4.0
	var target_315 := 7.0 * PI / 4.0

	return (
		absf(wrapf(angle - target_45, -PI, PI)) <= tolerance
		or absf(wrapf(angle - target_315, -PI, PI)) <= tolerance
	)


func _are_parallel_surfaces(a: Vector2, b: Vector2) -> bool:
	if a == Vector2.ZERO or b == Vector2.ZERO:
		return false

	var tolerance := deg_to_rad(WALL_RUN_PARALLEL_TOLERANCE_DEG)
	return absf(a.normalized().dot(b.normalized())) >= cos(tolerance)


func _perform_jump(spin: bool) -> void:
	var from_ground := _is_surface_state(current_state) and is_on_floor()
	var horizontal_speed := Gvelocity.x if from_ground else velocity.x
	var rotation := Player_collision.rotation if from_ground else 0.0

	wall_run_jump_pending = false
	if from_ground:
		var launch_normal := get_floor_normal()
		if _is_wall_run_surface(launch_normal):
			wall_run_jump_pending = true
			wall_run_jump_normal = launch_normal

	velocity = Vector2(horizontal_speed, JUMP_VELOCITY).rotated(rotation)
	_change_state(State.AIR)

	is_jumping = true
	jump_buffer_timer = 0.0
	coyote_timer = 0.0
	triple_jump_timer = 0.0


func _handle_landings() -> void:
	if not is_on_floor() or _is_surface_state(current_state):
		return

	var floor_normal := get_floor_normal()

	# Ignore contacts where the player is moving away from the surface.
	if velocity.dot(floor_normal) > 0.0:
		return

	var carry_wall_run_speed := (
		wall_run_jump_pending
		and _is_wall_run_surface(floor_normal)
		and _are_parallel_surfaces(wall_run_jump_normal, floor_normal)
	)
	var carried_speed := velocity.dot(Vector2(-floor_normal.y, floor_normal.x))

	sprite.rotation = 0.0
	is_side_flipping = false

	if current_state in [State.AIR, State.GP_FALL, State.DIVE]:
		triple_jump_timer = 0.16

		if current_state == State.DIVE and jump_buffer_timer > 0.0:
			velocity.y = JUMP_VELOCITY * 0.9
			velocity.x *= 1.5
			jump_buffer_timer = 0.0
			wall_run_jump_pending = false
			_change_state(State.AIR)
			return

		_change_state(State.GROUND)

		if carry_wall_run_speed:
			Gvelocity.x = carried_speed

	wall_run_jump_pending = false


func _change_state(new_state: State) -> void:
	if current_state == new_state:
		return

	var previous_state := current_state
	current_state = new_state
	state_timer = 0.12

	if not _is_surface_state(new_state):
		up_direction = Vector2.UP



	match new_state:
		State.GROUND:
			_handle_player_rotation(true)
			if not _is_surface_state(previous_state):
				var normal := get_floor_normal() if is_on_floor() else Vector2.UP
				Gvelocity.x = velocity.dot(Vector2(-normal.y, normal.x))

		State.DASH:
			dash_timer = DASH_DURATION

		State.DIVE:
			dive_duration_timer = Dive_duration_time
			dive_buffer_timer = Dive_buffer_time
			dive_dir = Vector2.ZERO

		State.BONK:
			# Do not overwrite velocity here: take_damage() sets its knockback.
			pass
		
		State.BACKFLIP:
			backflip_timer = Backflip_duration

		State.LEDGE_JUMP:
			ledge_jump_buffer_timer = ledge_jump_buffer_duration


func _update_wall_contact(delta: float) -> void:
	if is_on_wall():
		var normal := get_wall_normal()
		if absf(normal.x) > 0.01:
			last_wall_normal = normal.normalized()
		wall_grace_timer = 0.1
	else:
		wall_grace_timer = maxf(wall_grace_timer - delta, 0.0)


func _update_timers(delta: float) -> void:
	triple_jump_timer = maxf(triple_jump_timer - delta, 0.0)
	wall_jump_lockout = maxf(wall_jump_lockout - delta, 0.0)
	ground_lock_timer = maxf(ground_lock_timer - delta, 0.0)
	dash_cooldown_timer = maxf(dash_cooldown_timer - delta, 0.0)
	state_timer = maxf(state_timer - delta, 0.0)
	invincible_timer = maxf(invincible_timer - delta, 0.0)

	if Input.is_action_just_pressed("jump"):
		jump_buffer_timer = 0.12
	else:
		jump_buffer_timer = maxf(jump_buffer_timer - delta, 0.0)

	if is_on_floor():
		coyote_timer = 0.12
	else:
		coyote_timer = maxf(coyote_timer - delta, 0.0)

	if dive_buffer_timer > 0.0:
		dive_buffer_timer = maxf(dive_buffer_timer - delta, 0.0)
	if dive_duration_timer > 0.0:
		dive_duration_timer = maxf(dive_duration_timer - delta, 0.0)
	if wall_extension_timer > 0.0:
		wall_extension_timer = maxf(wall_extension_timer - delta, 0.0)
	if backflip_timer > 0.0:
		backflip_timer = maxf(backflip_timer - delta, 0.0)
	if perfect_ledge_exit_timer > 0.0:
		perfect_ledge_exit_timer = maxf(perfect_ledge_exit_timer - delta, 0.0)

	if current_state in [State.LEDGE_PULL, State.LEDGE_GRAB, State.LEDGE_JUMP]:
		ledge_pull_buffer_timer = maxf(ledge_pull_buffer_timer - delta, 0.0)
	else:
		ledge_pull_buffer_timer = ledge_pull_buffer_duration

	if current_state != State.LEDGE_GRAB:
		ledge_lock = false


func _animate(delta: float) -> void:
	if not is_instance_valid(sprite):
		return

	sprite.flip_h = facing == -1

	var spin_speeds := {
		State.GP_STALL: 2360.0,
		State.BACKFLIP: Backflip_rotation,
		State.LEDGE_JUMP: ledge_exit_rotation
	}

	if spin_speeds.has(current_state):
		sprite.rotation += facing * deg_to_rad(spin_speeds[current_state]) * delta
	elif not _is_surface_state(current_state):
		sprite.rotation = 0.0
		Player_collision.rotation = 0.0

	match current_state:
		State.GROUND:
			if absf(Gvelocity.x) < 20.0:
				_play_anim(&"idle", &"walk")
			elif absf(Gvelocity.x) > 220.0:
				_play_anim(&"run", &"walk")
			else:
				_play_anim(&"walk", &"idle")
		State.DRIFT:
			_play_anim(&"drift", &"run")
		State.DASH:
			_play_anim(&"dash", &"run")
		State.AIR:
			_play_anim(&"jump" if velocity.y < 0.0 else &"fall", &"fall")
		State.DIVE:
			_play_anim(&"dash", &"fall")
		State.CROUCH:
			_play_anim(&"crouch", &"idle")
		State.WALL:
			_play_anim(&"wall_slide", &"fall")
		State.GP_STALL:
			_play_anim(&"gp_stall", &"fall")
		State.GP_FALL:
			_play_anim(&"gp_fall", &"fall")
		State.BONK:
			_play_anim(&"bonk", &"fall")
		State.DEATH:
			_play_anim(&"die", &"fall")
		State.BACKFLIP:
			_play_anim(&"jump", &"fall")
		State.LEDGE_GRAB:
			_play_anim(&"wall_slide", &"fall")
		State.LEDGE_JUMP:
			_play_anim(&"jump", &"fall")
		State.LEDGE_PULL:
			_play_anim(&"wall_slide", &"fall")
		State.WATER:
			_play_anim(&"fall", &"idle")


func _handle_perfect_ledge_exit_speed() -> void:
	if perfect_exit_speed == 0.0:
		return

	if perfect_ledge_exit_timer <= 0.0:
		perfect_exit_speed = 0.0
		perfect_ledge_exit_timer = perfect_ledge_exit_window



func _handle_player_rotation(snap: bool = false) -> void:
	var best_normal := Vector2.ZERO

	# 1. If Godot recognizes the floor (up to your 89° floor_max_angle), use it directly
	if is_on_floor():
		best_normal = get_floor_normal()
	# 2. Fallback to slide collisions using your 89-degree threshold (cos(89°) ≈ 0.017)
	else:
		var best_dot := 0.017
		for i in get_slide_collision_count():
			var normal := get_slide_collision(i).get_normal()
			var dot := normal.dot(up_direction)
			if dot > best_dot:
				best_dot = dot
				best_normal = normal

	if best_normal != Vector2.ZERO:
		up_direction = best_normal
		var target_angle := best_normal.angle() + PI / 2
		if is_zero_approx(target_angle):
			target_angle = 0.0
		Player_collision.rotation = target_angle
		if snap:
			sprite.rotation = target_angle
		else:
			sprite.rotation = lerp_angle(sprite.rotation, target_angle, 0.25)
#endregion

func _get_accel() -> float:
	var accel: float
	if current_state in [State.GROUND, State.DRIFT]:
		accel = ACCEL * (1  - abs(Gvelocity.x)/ TOP_SPEED)
#region aeral states -----------------------------------------------------------------------------------------
	elif current_state in [State.AIR]:
		if abs(velocity.x) > TOP_SPEED:
			accel = AIR_DRAG
		else:
			accel = AIR_ACCEL * (1  - abs(velocity.x)/ TOP_SPEED)
	
#endregion


	return accel
