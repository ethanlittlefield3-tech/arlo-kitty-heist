# Menus and display: where the pictures come from

Everything here is made for BREACH, by the scripts named below, and is free for any use (CC0).

| File | Made by |
| --- | --- |
| `type/*.ttf` | Our own lettering, drawn by `type/make_type.py`: no outline comes from another typeface. |
| `menu/wall_word.png`, `menu/wall_word.gdshaderinc`, `menu/cut_path.gd` | `type/make_wall.py`, from that lettering: how far each point of the title's wall is from a letter, and the way the saw goes. |
| `menu/wall_hole.png` | `type/make_wall.py`: the broken hole beside the menu's other pages. |
| `menu/concrete.webp` | `type/make_concrete.py`. |
| `menu/wall.gdshader`, `menu/dust.gdshader`, `menu/wall_pieces.gd` | The wall, its dust and its pieces, written for the game. |
| `menu/pegs.gdshader`, `menu/medal.gdshader` | The spikes driven into the wall and the medal plates, painted in code for the game. |
| `hud/smear.png`, `hud/crack.png` | `hud/make_glass.py`: dust and wiped smears, and four broken places. |
| `hud/helmet_frame.gd`, `hud/*.gdshader` | The helmet, its glass and its console, built and painted in code for the game. |

Run a script again only when its numbers change; the game needs none of them.
