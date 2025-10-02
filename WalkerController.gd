extends CharacterBody3D

# ============================================================================
# PROCEDURAL SPHERE WALKER - DUAL-LEG STATE MACHINE ARCHITECTURE
# ============================================================================
# Core Principle: Each leg is an independent agent that predicts body movement
# and plants itself accordingly. The body moves only when legs are ready.
# This creates a "pull" relationship where legs drive the body forward.
# ============================================================================

# ===========================
# EXPORTED PARAMETERS (Art-Directable)
# ===========================

@export_category("Movement")
@export var walk_speed: float = 3.0  # Target movement speed
@export var acceleration: float = 8.0  # How fast we reach target speed
@export var turn_speed: float = 10.0  # Rotation speed

@export_category("Leg Configuration")
@export var stance_width: float = 0.6  # Distance between legs (left/right)
@export var step_length: float = 1.0  # How far forward the leg reaches (lower = faster cadence)
@export var step_height: float = 0.3  # Arc height during swing phase
@export var step_duration: float = 0.25  # Time for one step (seconds) - lower = snappier
@export var leg_offset_forward: float = 0.2  # Legs positioned slightly forward of body center
@export var step_trigger_distance: float = 0.5  # Distance from body before leg triggers step (CRITICAL for rhythm)

@export_category("Stability")
@export var body_height: float = 0.8  # Height of body above ground
@export var ground_raycast_length: float = 2.0  # How far to check for ground
@export var idle_threshold: float = 0.1  # Speed below which we're considered idle
@export var foot_return_speed: float = 5.0  # How fast feet return to rest position when idle

@export_category("Advanced Tuning")
@export var min_step_interval: float = 0.05  # Minimum time between ANY steps (anti-stutter)
@export var prediction_multiplier: float = 0.6  # How far ahead to predict foot placement (0.5-1.0)

@export_category("Debug Visualization")
@export var show_debug: bool = true  # Toggle debug visuals
@export var leg_size: Vector3 = Vector3(0.2, 0.2, 0.2)  # Visual leg cube size

# ===========================
# LEG STATE MACHINE
# ===========================

enum LegState { PLANTED, SWINGING }

class Leg:
    var state: LegState = LegState.PLANTED
    var current_position: Vector3 = Vector3.ZERO  # World position
    var target_position: Vector3 = Vector3.ZERO  # Where leg wants to go
    var swing_start_pos: Vector3 = Vector3.ZERO  # Position when swing began
    var swing_progress: float = 0.0  # 0.0 to 1.0 during swing
    var rest_offset: Vector3  # Offset from body center when idle (local space)
    var mesh: MeshInstance3D  # Visual representation
    var name: String
    
    func _init(offset: Vector3, leg_name: String):
        rest_offset = offset
        name = leg_name

# ===========================
# INTERNAL STATE
# ===========================

var left_leg: Leg
var right_leg: Leg
var input_direction: Vector3 = Vector3.ZERO
var desired_velocity: Vector3 = Vector3.ZERO
var current_speed: float = 0.0
var is_moving: bool = false

# Gait coordination - ensures strict alternation
var last_leg_to_step: Leg = null  # Tracks which leg stepped last
var time_since_last_step: float = 0.0

# Parent container for legs (so they don't get affected by body rotation)
var leg_container: Node3D

# ===========================
# INITIALIZATION
# ===========================

func _ready():
    print("\n========================================")
    print("=== PROCEDURAL WALKER INITIALIZING ===")
    print("========================================")
    
    # DIAGNOSTIC: Check scene structure
    print("\n[DIAGNOSTIC] Scene Structure Check:")
    print("  - This node name: ", name)
    print("  - This node type: ", get_class())
    print("  - Parent exists: ", get_parent() != null)
    if get_parent():
        print("  - Parent name: ", get_parent().name)
        print("  - Parent type: ", get_parent().get_class())
        print("  - Parent children count: ", get_parent().get_child_count())
    
    print("\n[DIAGNOSTIC] Initial State:")
    print("  - Body position: ", global_position)
    print("  - Body height setting: ", body_height)
    print("  - Is on floor: ", is_on_floor())
    
    # Wait for the scene tree to be fully ready
    await get_tree().process_frame
    
    print("\n[POST-FRAME WAIT] Scene should be ready now")
    
    # Create container for legs in the scene root
    leg_container = Node3D.new()
    leg_container.name = "LegContainer"
    
    if get_parent():
        get_parent().add_child(leg_container)
        
        # Wait another frame to ensure it's in the tree
        await get_tree().process_frame
        
        print("\n[LEG CONTAINER] Created and added to parent")
        print("  - Container position: ", leg_container.global_position)
        print("  - Container in tree: ", leg_container.is_inside_tree())
    else:
        print("\n[ERROR] No parent found! Cannot create leg container!")
        return
    
    # Initialize legs with their rest offsets (relative to body)
    left_leg = Leg.new(Vector3(-stance_width/2, 0, leg_offset_forward), "LeftLeg")
    right_leg = Leg.new(Vector3(stance_width/2, 0, leg_offset_forward), "RightLeg")
    print("\n[LEGS] Leg objects created")
    print("  - Left leg rest offset: ", left_leg.rest_offset)
    print("  - Right leg rest offset: ", right_leg.rest_offset)
    
    # Create visual representations for legs
    _create_leg_visuals()
    
    # Position legs initially at rest positions
    _initialize_leg_positions()
    
    print("\n[FINAL CHECK]")
    print("  - Left leg mesh exists: ", left_leg.mesh != null)
    print("  - Right leg mesh exists: ", right_leg.mesh != null)
    if left_leg.mesh:
        print("  - Left leg mesh in tree: ", left_leg.mesh.is_inside_tree())
        print("  - Left leg mesh visible: ", left_leg.mesh.visible)
        print("  - Left leg mesh position: ", left_leg.mesh.global_position)
    if right_leg.mesh:
        print("  - Right leg mesh in tree: ", right_leg.mesh.is_inside_tree())
        print("  - Right leg mesh visible: ", right_leg.mesh.visible)
        print("  - Right leg mesh position: ", right_leg.mesh.global_position)
    
    print("\n✓ Walker initialized successfully")
    print("  - Body position: ", global_position)
    print("  - Use WASD to move, watch the legs step!")
    print("  - Press SPACE for runtime debug info")
    print("========================================\n")

func _create_leg_visuals():
    print("\n[CREATING LEG VISUALS]")
    
    # Create cube meshes to represent legs
    for leg in [left_leg, right_leg]:
        print("  Creating mesh for: ", leg.name)
        
        var mesh_instance = MeshInstance3D.new()
        mesh_instance.name = leg.name
        var box_mesh = BoxMesh.new()
        box_mesh.size = leg_size
        mesh_instance.mesh = box_mesh
        
        print("    - Mesh instance created")
        print("    - Box size: ", leg_size)
        
        # Create bright, distinct material for each leg
        var material = StandardMaterial3D.new()
        if leg == left_leg:
            material.albedo_color = Color(1.0, 0.2, 0.2)  # Bright red for left
            print("    - Color: BRIGHT RED")
        else:
            material.albedo_color = Color(0.2, 0.2, 1.0)  # Bright blue for right
            print("    - Color: BRIGHT BLUE")
        
        # Make them emissive so they're always visible
        material.emission_enabled = true
        material.emission = material.albedo_color
        material.emission_energy = 0.5
        
        mesh_instance.material_override = material
        print("    - Material applied (emissive)")
        
        # Add to leg container (not to body, so they don't rotate with it)
        if leg_container:
            leg_container.add_child(mesh_instance)
            leg.mesh = mesh_instance
            print("    - Added to leg container")
            print("    - Mesh is in tree: ", mesh_instance.is_inside_tree())
        else:
            print("    - [ERROR] Leg container doesn't exist!")
        
        print("  ✓ ", leg.name, " visual created")

func _initialize_leg_positions():
    print("\n[INITIALIZING LEG POSITIONS]")
    
    # Get ground height first
    var ground_y = _get_ground_height(global_position)
    print("  - Ground height detected: ", ground_y)
    
    # Set body to correct height WITHOUT physics snap
    var target_body_y = ground_y + body_height
    print("  - Target body height: ", target_body_y)
    print("  - Current body height: ", global_position.y)
    
    # Smoothly adjust if needed (avoid snap)
    if abs(global_position.y - target_body_y) > 0.01:
        print("  - Adjusting body height from ", global_position.y, " to ", target_body_y)
        global_position.y = target_body_y
    
    var body_pos = global_position
    var body_forward = -global_transform.basis.z
    var body_right = global_transform.basis.x
    
    print("  - Body forward: ", body_forward)
    print("  - Body right: ", body_right)
    
    for leg in [left_leg, right_leg]:
        leg.current_position = body_pos + body_right * leg.rest_offset.x + body_forward * leg.rest_offset.z
        leg.current_position.y = ground_y
        leg.target_position = leg.current_position
        
        print("  - ", leg.name, " calculated position: ", leg.current_position)
        
        # Immediately update visual position
        if leg.mesh:
            leg.mesh.global_position = leg.current_position
            print("    - Mesh set to position: ", leg.current_position)
            print("    - Mesh actual position: ", leg.mesh.global_position)
            print("    - Mesh visible: ", leg.mesh.visible)
            print("    - Mesh in tree: ", leg.mesh.is_inside_tree())
        else:
            print("    - [ERROR] No mesh for ", leg.name)
    
    print("[INITIALIZATION COMPLETE]\n")

# ===========================
# MAIN LOOP
# ===========================

func _physics_process(delta: float):
    # Don't run until initialization is complete
    if left_leg == null or right_leg == null:
        return
    
    # 1. Gather input and determine desired movement
    _process_input(delta)
    
    # 2. Update leg state machines (this is where the magic happens)
    _update_legs(delta)
    
    # 3. Move the body based on current velocity
    _move_body(delta)
    
    # 4. Update visual representations
    _update_leg_visuals()

# ===========================
# INPUT HANDLING
# ===========================

func _process_input(_delta: float):
    # Gather WASD input
    input_direction = Vector3.ZERO
    
    if Input.is_action_pressed("ui_up"):  # W
        input_direction.z -= 1
    if Input.is_action_pressed("ui_down"):  # S
        input_direction.z += 1
    if Input.is_action_pressed("ui_left"):  # A
        input_direction.x -= 1
    if Input.is_action_pressed("ui_right"):  # D
        input_direction.x += 1
    
    # Normalize to prevent faster diagonal movement
    input_direction = input_direction.normalized()
    
    # Calculate desired velocity in world space
    if input_direction.length() > 0:
        desired_velocity = input_direction * walk_speed
        is_moving = true
    else:
        desired_velocity = Vector3.ZERO
        is_moving = false

# ===========================
# LEG UPDATE LOGIC (THE CORE ALGORITHM)
# ===========================

func _update_legs(delta: float):
    var body_pos = global_position
    var move_dir = desired_velocity.normalized() if is_moving else Vector3.ZERO
    
    # Track time for gait coordination
    time_since_last_step += delta
    
    # If idle, smoothly return feet to rest positions
    if not is_moving and velocity.length() < idle_threshold:
        _return_feet_to_rest(delta)
        last_leg_to_step = null  # Reset alternation when idle
        return
    
    # Update each leg independently
    for leg in [left_leg, right_leg]:
        if leg.state == LegState.PLANTED:
            _update_planted_leg(leg, body_pos, move_dir, delta)
        elif leg.state == LegState.SWINGING:
            _update_swinging_leg(leg, delta)

func _update_planted_leg(leg: Leg, body_pos: Vector3, move_dir: Vector3, _delta: float):
    # PLANTED LEG LOGIC:
    # Check if this leg needs to take a step (is it too far behind?)
    
    var leg_to_body = body_pos - leg.current_position
    leg_to_body.y = 0  # Only consider horizontal distance
    
    var distance_from_body = leg_to_body.length()
    
    # Only trigger step if:
    # 1. We're moving
    # 2. Leg is stretched beyond trigger distance
    # 3. The OTHER leg isn't currently swinging (alternating gait)
    # 4. Enough time has passed since last step
    # 5. This leg is NOT the one that just stepped (strict alternation)
    var other_leg = right_leg if leg == left_leg else left_leg
    var can_step = (
        is_moving and 
        distance_from_body > step_trigger_distance and 
        other_leg.state == LegState.PLANTED and
        time_since_last_step > min_step_interval and
        leg != last_leg_to_step  # NEW: Enforce alternation
    )
    
    if can_step:
        _begin_step(leg, body_pos, move_dir)

func _update_swinging_leg(leg: Leg, delta: float):
    # SWINGING LEG LOGIC:
    # Interpolate leg position along an arc from start to target
    
    leg.swing_progress += delta / step_duration
    
    if leg.swing_progress >= 1.0:
        # Step complete - plant the leg
        leg.current_position = leg.target_position
        leg.state = LegState.PLANTED
        leg.swing_progress = 0.0
        print(leg.name, " planted at: ", leg.current_position)
    else:
        # Calculate arc position (parabolic trajectory for natural motion)
        var t = leg.swing_progress
        var smoothed_t = _smooth_step(t)  # Ease-in-out for more natural motion
        
        # Linear interpolation between start and target
        var horizontal_pos = leg.swing_start_pos.lerp(leg.target_position, smoothed_t)
        
        # Add vertical arc (parabolic: highest at t=0.5)
        var arc_height = step_height * sin(t * PI)
        horizontal_pos.y += arc_height
        
        leg.current_position = horizontal_pos

func _begin_step(leg: Leg, body_pos: Vector3, move_dir: Vector3):
    # Calculate where the leg should land (PREDICTIVE PLACEMENT)
    # This is key: we predict where the body WILL BE, not where it IS
    
    var prediction_time = step_duration * prediction_multiplier
    var predicted_body_pos = body_pos + desired_velocity * prediction_time
    
    # Calculate target foot position
    var body_right = global_transform.basis.x
    var body_forward = -global_transform.basis.z
    
    # Lateral offset (left or right)
    var lateral_offset = body_right * leg.rest_offset.x
    
    # Forward offset (in direction of movement, or default forward)
    var forward_offset: Vector3
    if move_dir.length() > 0:
        forward_offset = move_dir * step_length
    else:
        forward_offset = body_forward * leg_offset_forward
    
    # Combine to get target position
    var target = predicted_body_pos + lateral_offset + forward_offset
    target.y = _get_ground_height(target)
    
    # Begin swing
    leg.state = LegState.SWINGING
    leg.swing_start_pos = leg.current_position
    leg.target_position = target
    leg.swing_progress = 0.0
    
    # Update gait coordination trackers
    time_since_last_step = 0.0
    last_leg_to_step = leg  # Remember which leg just stepped
    
    # Debug with distance info
    var step_distance = leg.swing_start_pos.distance_to(target)
    print(leg.name, " stepping | distance: ", snappedf(step_distance, 0.01))

func _return_feet_to_rest(delta: float):
    # When idle, smoothly move feet back to their natural rest positions
    var body_pos = global_position
    var body_forward = -global_transform.basis.z
    var body_right = global_transform.basis.x
    var ground_y = _get_ground_height(body_pos)
    
    for leg in [left_leg, right_leg]:
        # Calculate ideal rest position
        var rest_pos = body_pos + body_right * leg.rest_offset.x + body_forward * leg.rest_offset.z
        rest_pos.y = ground_y
        
        # Smoothly interpolate toward rest position
        var distance_to_rest = leg.current_position.distance_to(rest_pos)
        
        if distance_to_rest > 0.01:  # Only move if not already at rest
            leg.current_position = leg.current_position.lerp(rest_pos, foot_return_speed * delta)
            leg.target_position = rest_pos
            
            # Ensure leg is planted during rest
            leg.state = LegState.PLANTED
        else:
            # Snap to exact position when close enough
            leg.current_position = rest_pos
            leg.target_position = rest_pos
            leg.state = LegState.PLANTED

# ===========================
# BODY MOVEMENT
# ===========================

func _move_body(delta: float):
    # Apply gravity only if significantly off the ground
    var ground_height = _get_ground_height(global_position)
    var target_height = ground_height + body_height
    var height_difference = abs(global_position.y - target_height)
    
    # Only apply physics if we're actually falling or need correction
    if height_difference > 0.1:  # Significant difference
        if not is_on_floor():
            velocity.y -= 9.8 * delta
        else:
            velocity.y = 0
    else:
        # We're at the right height, lock it smoothly
        velocity.y = 0
        global_position.y = target_height
    
    # Smoothly accelerate toward desired velocity
    var target_velocity_xz = Vector2(desired_velocity.x, desired_velocity.z)
    var current_velocity_xz = Vector2(velocity.x, velocity.z)
    current_velocity_xz = current_velocity_xz.lerp(target_velocity_xz, acceleration * delta)
    
    velocity.x = current_velocity_xz.x
    velocity.z = current_velocity_xz.y
    
    # Rotate body to face movement direction
    if is_moving and desired_velocity.length() > 0.1:
        var target_angle = atan2(desired_velocity.x, desired_velocity.z)
        var current_angle = rotation.y
        rotation.y = lerp_angle(current_angle, target_angle, turn_speed * delta)
    
    # Apply movement
    move_and_slide()

# ===========================
# UTILITY FUNCTIONS
# ===========================

func _get_ground_height(pos: Vector3) -> float:
    # Raycast downward to find ground
    var space_state = get_world_3d().direct_space_state
    var query = PhysicsRayQueryParameters3D.create(
        pos + Vector3.UP * 0.5,
        pos + Vector3.DOWN * ground_raycast_length
    )
    
    var result = space_state.intersect_ray(query)
    if result:
        return result.position.y
    return 0.0  # Default ground level

func _smooth_step(t: float) -> float:
    # Smoothstep function for ease-in-out interpolation
    return t * t * (3.0 - 2.0 * t)

# ===========================
# VISUALIZATION
# ===========================

func _update_leg_visuals():
    # Update mesh positions to match leg positions
    if left_leg.mesh:
        left_leg.mesh.global_position = left_leg.current_position
    if right_leg.mesh:
        right_leg.mesh.global_position = right_leg.current_position

# ===========================
# DEBUG INFO
# ===========================

func _process(_delta: float):
    if show_debug and Input.is_action_just_pressed("ui_accept"):  # Space bar
        print("=== Walker Debug ===")
        print("Body Pos: ", global_position)
        print("Velocity: ", velocity)
        print("Left Leg State: ", "PLANTED" if left_leg.state == LegState.PLANTED else "SWINGING")
        print("Right Leg State: ", "PLANTED" if right_leg.state == LegState.PLANTED else "SWINGING")
        print("Left Leg Pos: ", left_leg.current_position)
        print("Right Leg Pos: ", right_leg.current_position)
        print("Is Moving: ", is_moving)
