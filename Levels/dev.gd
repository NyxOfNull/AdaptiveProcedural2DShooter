class_name Dev
extends RefCounted
## True while running from the editor or a DEBUG export; false in a RELEASE export.

static func enabled() -> bool:
	return OS.is_debug_build()
