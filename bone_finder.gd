# bone_finder.gd
extends Skeleton3D

func _ready():
    print("--- BONE NAME LIST ---")
    var bone_count = get_bone_count()
    if bone_count == 0:
        print("!!! ERROR: No bones found in this skeleton. !!!")
    else:
        for i in range(bone_count):
            var bone_name = get_bone_name(i)
            print(i, ": ", bone_name)
    print("--- END OF LIST ---")
