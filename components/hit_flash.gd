class_name HitFlash
extends RefCounted
## Utility: briefly makes every mesh under a node glow a colour.
## Meshes with the metadata "glow" (eyes, visors, UI bars) are skipped.


static func flash(root: Node3D, color: Color, duration: float) -> void:
	if not is_instance_valid(root) or not root.is_inside_tree():
		return
	var tween := root.create_tween().set_parallel(true)
	var seen := {}
	for node in root.find_children("*", "MeshInstance3D", true, false):
		if node.has_meta("glow"):
			continue
		var mat := (node as MeshInstance3D).material_override as StandardMaterial3D
		if mat == null or seen.has(mat):
			continue
		seen[mat] = true
		mat.emission_enabled = true
		mat.emission = color
		mat.emission_energy_multiplier = 2.5
		tween.tween_property(mat, "emission_energy_multiplier", 0.0, duration)
	if seen.is_empty():
		tween.kill()
