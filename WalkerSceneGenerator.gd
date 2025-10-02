@tool  # Allows script to run in editor
extends EditorScript

# ============================================================================
# PROCEDURAL WALKER SCENE GENERATOR - FIXED VERSION
# ============================================================================
# This script creates the entire walker scene programmatically.
# 
# HOW TO USE:
# 1. Save this as "WalkerSceneGenerator.gd" in your project
# 2. Go to: File → Run (or press Ctrl+Shift+X)
# 3. Select this script
# 4. The scene will be generated and saved automatically
# ============================================================================

# Configuration
const SCENE_PATH = "res://walker_scene.tscn"
const WALKER_SCRIPT_PATH = "res://WalkerController.gd"

func _run():
    print("=== Starting Scene Generation ===")
    
    var root = _create_scene_root()
    var body = _create_walker_body(root)
    _create_floor(root)
    _create_camera(root)
    _create_lighting(root)
    
    # Save the scene
    var packed_scene = PackedScene.new()
    packed_scene.pack(root)
    
    var result = ResourceSaver.save(packed_scene, SCENE_PATH)
    if result == OK:
        print("✓ Scene saved successfully to: ", SCENE_PATH)
        print("✓ Open the scene and press F6 to run!")
        print("✓ You should see RED and BLUE leg cubes!")
    else:
        print("✗ Error saving scene: ", result)
    
    # Clean up temporary nodes
    root.queue_free()
    print("=== Generation Complete ===")

# ===========================
# SCENE ROOT
# ===========================

func _create_scene_root() -> Node3D:
    var root = Node3D.new()
    root.name = "WalkerScene"
    return root

# ===========================
# WALKER BODY (The Main Character)
# ===========================

func _create_walker_body(parent: Node3D) -> CharacterBody3D:
    print("Creating walker body...")
    
    # Main character body - FIXED: spawn at correct height to avoid snap
    var body = CharacterBody3D.new()
    body.name = "Walker"
    body.position = Vector3(0, 0.8, 0)  # Ground (0) + body_height (0.8) = 0.8
    parent.add_child(body)
    body.owner = parent
    
    # Collision shape
    var collision = CollisionShape3D.new()
    collision.name = "CollisionShape3D"
    var sphere_shape = SphereShape3D.new()
    sphere_shape.radius = 0.5
    collision.shape = sphere_shape
    body.add_child(collision)
    collision.owner = parent
    
    # Visual mesh (the sphere body)
    var mesh_instance = MeshInstance3D.new()
    mesh_instance.name = "BodyMesh"
    var sphere_mesh = SphereMesh.new()
    sphere_mesh.radius = 0.5
    sphere_mesh.height = 1.0
    mesh_instance.mesh = sphere_mesh
    
    # Material for the body - make it more visible
    var material = StandardMaterial3D.new()
    material.albedo_color = Color(0.95, 0.95, 0.75)
    material.metallic = 0.3
    material.roughness = 0.7
    mesh_instance.material_override = material
    
    body.add_child(mesh_instance)
    mesh_instance.owner = parent
    
    # Attach the walker controller script
    _attach_walker_script(body)
    
    print("✓ Walker body created at height 0.8 (should prevent snap)")
    return body

func _attach_walker_script(body: CharacterBody3D):
    # Check if script exists
    if not FileAccess.file_exists(WALKER_SCRIPT_PATH):
        print("⚠ Warning: Walker script not found at: ", WALKER_SCRIPT_PATH)
        print("  Create WalkerController.gd first, or update WALKER_SCRIPT_PATH")
        return
    
    var script = load(WALKER_SCRIPT_PATH)
    body.set_script(script)
    print("✓ Walker script attached")

# ===========================
# FLOOR (Ground Plane)
# ===========================

func _create_floor(parent: Node3D) -> StaticBody3D:
    print("Creating floor...")
    
    var floor = StaticBody3D.new()
    floor.name = "Floor"
    floor.position = Vector3(0, 0, 0)
    parent.add_child(floor)
    floor.owner = parent
    
    # Collision shape
    var collision = CollisionShape3D.new()
    collision.name = "CollisionShape3D"
    var box_shape = BoxShape3D.new()
    box_shape.size = Vector3(50, 1, 50)
    collision.shape = box_shape
    collision.position.y = -0.5  # Center the box at y=0
    floor.add_child(collision)
    collision.owner = parent
    
    # Visual mesh
    var mesh_instance = MeshInstance3D.new()
    mesh_instance.name = "FloorMesh"
    var box_mesh = BoxMesh.new()
    box_mesh.size = Vector3(50, 1, 50)
    mesh_instance.mesh = box_mesh
    mesh_instance.position.y = -0.5
    
    # Material for the floor - checkerboard-ish
    var material = StandardMaterial3D.new()
    material.albedo_color = Color(0.25, 0.3, 0.25)
    material.metallic = 0.0
    material.roughness = 1.0
    mesh_instance.material_override = material
    
    floor.add_child(mesh_instance)
    mesh_instance.owner = parent
    
    print("✓ Floor created at y=0")
    return floor

# ===========================
# CAMERA (Player Viewpoint)
# ===========================

func _create_camera(parent: Node3D) -> Camera3D:
    print("Creating camera...")
    
    var camera = Camera3D.new()
    camera.name = "Camera3D"
    camera.position = Vector3(6, 4, 6)  # Closer view
    camera.rotation_degrees = Vector3(-35, -45, 0)  # Angle down and toward center
    camera.fov = 75
    
    # Add to scene
    parent.add_child(camera)
    camera.owner = parent
    
    print("✓ Camera created - positioned for better leg visibility")
    return camera

# ===========================
# LIGHTING (Make It Look Good)
# ===========================

func _create_lighting(parent: Node3D):
    print("Creating lighting...")
    
    # Directional light (sun)
    var sun = DirectionalLight3D.new()
    sun.name = "Sun"
    sun.rotation_degrees = Vector3(-45, 30, 0)
    sun.light_energy = 1.2  # Brighter
    sun.shadow_enabled = true
    sun.light_color = Color(1.0, 0.98, 0.95)  # Slightly warm
    
    parent.add_child(sun)
    sun.owner = parent
    
    # Environment (skybox and ambient light)
    var world_environment = WorldEnvironment.new()
    world_environment.name = "WorldEnvironment"
    
    var environment = Environment.new()
    environment.background_mode = Environment.BG_SKY
    
    var sky = Sky.new()
    var sky_material = ProceduralSkyMaterial.new()
    sky_material.sky_top_color = Color(0.5, 0.65, 1.0)
    sky_material.sky_horizon_color = Color(0.75, 0.85, 0.95)
    sky_material.ground_bottom_color = Color(0.2, 0.25, 0.25)
    sky_material.ground_horizon_color = Color(0.4, 0.45, 0.45)
    sky.sky_material = sky_material
    
    environment.sky = sky
    environment.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
    environment.ambient_light_energy = 0.8  # Brighter ambient
    
    world_environment.environment = environment
    
    parent.add_child(world_environment)
    world_environment.owner = parent
    
    print("✓ Lighting created")

# ===========================
# HELPER: Create Material
# ===========================

func _create_material(color: Color, metallic: float = 0.0, roughness: float = 1.0) -> StandardMaterial3D:
    var material = StandardMaterial3D.new()
    material.albedo_color = color
    material.metallic = metallic
    material.roughness = roughness
    return material
