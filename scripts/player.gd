extends CharacterBody3D

signal mission_updated(score: int, time_remaining: float)

const WALK_SPEED := 7.0
const SPRINT_SPEED := 13.0
const JUMP_VELOCITY := 8.0
const GRAVITY := 22.0
const SWING_PULL := 19.0

var gravity_force := GRAVITY
var web_anchor: Vector3
var swinging := false
var collected := 0
var mission_time := 180.0
var can_collect := false

@onready var pivot: Node3D = $Pivot
@onready var camera: Camera3D = $Pivot/Camera3D
@onready var line: MeshInstance3D = $WebLine
@onready var animation: AnimationPlayer = $AnimationPlayer

func _ready() -> void:
	Input.set_mouse_mode(Input.MOUSE_MODE_CAPTURED)
	line.visible = false

func _input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and Input.get_mouse_mode() == Input.MOUSE_MODE_CAPTURED:
		pivot.rotate_y(-event.relative.x * 0.003)
		camera.rotate_x(-event.relative.y * 0.003)
		camera.rotation.x = clamp(camera.rotation.x, deg_to_rad(-65), deg_to_rad(65))
	if event.is_action_pressed("ui_cancel"):
		Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		Input.set_mouse_mode(Input.MOUSE_MODE_CAPTURED)
	if event.is_action_pressed("interact"):
		collect_nearest()

func _physics_process(delta: float) -> void:
	mission_time = max(0.0, mission_time - delta)
	mission_updated.emit(collected, mission_time)

	if not is_on_floor():
		velocity.y -= gravity_force * delta
	else:
		velocity.y = 0.0

	var input_dir := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	var direction := (pivot.transform.basis * Vector3(input_dir.x, 0, input_dir.y)).normalized()
	var speed := SPRINT_SPEED if Input.is_action_pressed("sprint") else WALK_SPEED

	if direction:
		var horizontal := Vector3(direction.x * speed, velocity.y, direction.z * speed)
		velocity.x = move_toward(velocity.x, horizontal.x, 16.0 * delta)
		velocity.z = move_toward(velocity.z, horizontal.z, 16.0 * delta)
		pivot.rotation.y = lerp_angle(pivot.rotation.y, atan2(direction.x, direction.z) + PI, 8.0 * delta)
	else:
		velocity.x = move_toward(velocity.x, 0.0, 8.0 * delta)
		velocity.z = move_toward(velocity.z, 0.0, 8.0 * delta)

	if is_on_floor() and Input.is_action_just_pressed("jump"):
		velocity.y = JUMP_VELOCITY

	if Input.is_action_just_pressed("web"):
		attach_web()
	if Input.is_action_just_released("web") or Input.is_action_just_pressed("release_web"):
		release_web()

	if swinging:
		apply_swing(delta)

	move_and_slide()
	update_web_line()

func attach_web() -> void:
	var forward := -camera.global_transform.basis.z
	var start := camera.global_position
	var end := start + forward * 80.0
	var space := get_world_3d().direct_space_state
	var query := PhysicsRayQueryParameters3D.create(start, end)
	var hit := space.intersect_ray(query)
	if hit:
		web_anchor = hit.position
		swinging = true
		line.visible = true

func release_web() -> void:
	swinging = false
	line.visible = false

func apply_swing(delta: float) -> void:
	var offset := global_position - web_anchor
	var distance := offset.length()
	if distance > 2.0:
		var tangent_direction := offset.normalized()
		velocity -= tangent_direction * (distance - 18.0) * 0.8 * delta
		velocity += -tangent_direction * SWING_PULL * delta
		var forward := pivot.global_transform.basis.z
		velocity += forward * 2.5 * delta

func update_web_line() -> void:
	if swinging:
		var length := global_position.distance_to(web_anchor)
		line.position = (global_position + web_anchor) * 0.5
		line.look_at(web_anchor, Vector3.UP)
		line.rotation.x += PI * 0.5
		line.scale = Vector3(0.035, length * 0.5, 0.035)

func collect_nearest() -> void:
	for node in get_tree().get_nodes_in_group("collectibles"):
		if node is Node3D and global_position.distance_to(node.global_position) < 3.0:
			node.queue_free()
		collected += 1
		mission_updated.emit(collected, mission_time)
		return
