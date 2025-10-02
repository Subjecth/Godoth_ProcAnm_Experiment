# This script runs in the editor and provides customizable scene snapshots.
@tool
extends Node

# --- CUSTOMIZATION OPTIONS ---
@export_group("Snapshot Configuration")
# If true, includes the node's class name, e.g., "(MeshInstance3D)".
@export var include_node_type: bool = true
# If true, shows which scene a node belongs to if it's an instance.
@export var include_owner_info: bool = true
# If true, skips Godot's internal nodes (names starting with "@").
@export var ignore_internal_nodes: bool = true
# If true, lists the saved properties for each node. (Can create large files!)
@export var include_properties: bool = false

# --- TRIGGER ---
@export_group("Actions")
# Click this checkbox in the Inspector to generate the file.
@export var generate_snapshot_now: bool = false:
    set(value):
        if value:
            print("Generating snapshot from editor...")
            _generate_scene_snapshot()
            # Reset the checkbox to behave like a button.
            self.set.call_deferred("generate_snapshot_now", false)

func _generate_scene_snapshot():
    var file_path = "res://scene_snapshot.txt"
    var file = FileAccess.open(file_path, FileAccess.WRITE)
    
    if file:
        var scene_root = get_tree().get_edited_scene_root()
        if scene_root:
            var scene_tree_string = _build_scene_tree_string(scene_root, "", true)
            file.store_string(scene_tree_string)
            file.close()
            print("Scene snapshot successfully generated at: ", file_path)
        else:
            print("Error: Could not find the edited scene root. Make sure you have a scene open.")
    else:
        print("An error occurred. Error: ", FileAccess.get_open_error())

func _build_scene_tree_string(node, prefix, is_last):
    if ignore_internal_nodes and node.name.begins_with("@"):
        return ""

    var string_builder = prefix
    var branch_char = "└── " if is_last else "├── "
    var indent_char = "    " if is_last else "│   "
    string_builder += branch_char
    string_builder += node.get_name()
    
    if include_node_type:
        string_builder += " (" + node.get_class() + ")"
    
    if include_owner_info and node.owner and node.owner != get_tree().get_edited_scene_root():
        string_builder += " [owner: " + node.owner.get_name() + "]"
    
    string_builder += "\n"

    # --- NEW: Property Inclusion Logic ---
    if include_properties:
        var property_prefix = prefix + indent_char
        string_builder += _get_formatted_properties(node, property_prefix)
    # ------------------------------------

    for i in range(node.get_child_count()):
        string_builder += _build_scene_tree_string(node.get_child(i), prefix + indent_char, i == node.get_child_count() - 1)

    return string_builder

# Helper function to get and format a node's properties.
func _get_formatted_properties(node, prefix):
    var properties = node.get_property_list()
    var filtered_props = []
    
    # First, filter to get only the properties we care about.
    for prop in properties:
        # We only want properties that are saved with the scene.
        var usage = prop.usage
        if not (usage & PROPERTY_USAGE_STORAGE):
            continue
        # Skip properties with names that are often internal.
        if prop.name.begins_with("...") or prop.name.begins_with("_"):
            continue
        filtered_props.append(prop)
        
    if filtered_props.is_empty():
        return ""

    # Now, build the string for the filtered properties.
    var prop_string = ""
    for i in range(filtered_props.size()):
        var prop = filtered_props[i]
        var is_last_prop = (i == filtered_props.size() - 1)
        var prop_branch = "└── " if is_last_prop else "├── "
        
        var value = node.get(prop.name)
        var value_str = _format_property_value(value)
        
        prop_string += prefix + prop_branch + prop.name + ": " + value_str + "\n"
        
    return prop_string

# Helper function to make property values more readable.
func _format_property_value(value):
    if value is String or value is NodePath:
        # Put strings in quotes to distinguish them from other types.
        return '"' + str(value) + '"'
    if value is Resource:
        # For resources, the path is the most useful identifier.
        if value.resource_path:
            return value.resource_path.get_file() + ' (' + value.get_class() + ')'
        else:
            return '[' + value.get_class() + ']' # Internal or built-in resource.
    if value == null:
        return "null"
    
    # For everything else (vectors, numbers, bools, etc.), the default string is fine.
    return str(value)
