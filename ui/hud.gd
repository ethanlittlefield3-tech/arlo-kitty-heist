extends CanvasLayer
## Stand-in for the Hud autoload: same calls, does nothing.

func begin(_player: Node, _camera: Camera3D = null) -> void: pass
func finish() -> void: pass
func task(_text: String, _where: Variant = null) -> void: pass
func say(_text: String, _seconds := 4.0) -> void: pass
func prompt(_action: StringName, _text := "") -> void: pass
func prompt_done() -> void: pass
func hurt(_from: Vector3, _amount := 0.2) -> void: pass
func boss(_node: Node) -> void: pass
func mark(_node: Node3D, _kind := &"prop", _word := "") -> void: pass
func unmark(_node: Node3D) -> void: pass
