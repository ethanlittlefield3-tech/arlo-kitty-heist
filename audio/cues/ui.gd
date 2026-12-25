class_name SfxCuesUi
extends RefCounted
## Menus and messages. The signals (task_new, wave_start ...) are played by the music, on its beat, when it is on.

const U := &"UI"

const CUES := {
	&"move": {"gap": 0.02, "most": 3, "layers": [{"s": "ui/move", "db": 0.0, "ear": true, "bus": U, "vary": 0.03}]},
	&"pick": {"gap": 0.03, "most": 2, "layers": [{"s": "ui/pick", "db": 0.0, "ear": true, "bus": U, "vary": 0.0}]},
	&"back": {"gap": 0.03, "most": 2, "layers": [{"s": "ui/back", "db": 0.0, "ear": true, "bus": U, "vary": 0.0}]},
	&"title_hit": {"gap": 0.3, "most": 1, "layers": [{"s": "ui/start", "db": 0.0, "ear": true, "bus": U, "vary": 0.0}]},
	&"say": {"gap": 0.1, "most": 1, "layers": [{"s": "ui/say", "db": 0.0, "ear": true, "bus": U}]},
	&"task_new": {"gap": 0.2, "most": 1, "layers": [{"s": "ui/say", "db": 3.0, "ear": true, "bus": U}]},
	&"task_done": {"gap": 0.2, "most": 1, "layers": [{"s": "ui/pick", "db": 0.0, "ear": true, "bus": U}]},
	&"wave_start": {"gap": 0.5, "most": 1, "layers": [{"s": "ui/start", "db": 0.0, "ear": true, "bus": U}]},
	&"boss_start": {"gap": 1.0, "most": 1, "layers": [{"s": "ui/start", "db": 2.0, "ear": true, "bus": U}]},
	&"win": {"gap": 1.0, "most": 1, "layers": [{"s": "ui/start", "db": 0.0, "ear": true, "bus": U}]},
	&"lose": {"gap": 1.0, "most": 1, "layers": [{"s": "ui/back", "db": 0.0, "ear": true, "bus": U}]},
	&"ring_pass": {"gap": 0.05, "most": 2, "layers": [{"s": "gadgets/ready", "db": 0.0, "ear": true, "bus": U, "vary": 0.0}]},
	&"ears_ring": {"gap": 1.0, "most": 1, "layers": [{"s": "ui/ears", "db": 0.0, "ear": true, "bus": U, "vary": 0.0}]},
}
