class_name SfxCues
extends RefCounted
## Every cue table, and which ground or wall sounds like which.

## Surface names from the game -> the word in our file names.
const STUFF := {
	&"concrete": "concrete", &"asphalt": "concrete", &"stone": "concrete", &"brick": "concrete", &"plaster": "concrete",
	&"metal": "metal", &"steel": "metal", &"iron": "metal", &"robot": "metal", &"car": "metal",
	&"glass": "glass", &"wood": "wood", &"dirt": "dirt", &"soil": "dirt", &"grass": "dirt", &"sand": "dirt",
	&"water": "water", &"field": "field",
}


static func tables() -> Array[Dictionary]:
	return [SfxCuesExo.CUES, SfxCuesGadgets.CUES, SfxCuesBreaking.CUES, SfxCuesRobots.CUES, SfxCuesCity.CUES, SfxCuesUi.CUES, SfxCuesScenes.CUES]
