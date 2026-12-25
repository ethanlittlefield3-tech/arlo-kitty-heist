# Where the city's assets come from

Everything here was made for this game by its own scripts. No downloaded models, textures or fonts.

| Files | Made by |
| --- | --- |
| `textures/arch_alb.webp`, `arch_nrm.webp`, `arch_orm.webp` (20 surfaces) | `make/textures.py`: `python3 textures.py <folder>` |
| `textures/grime.png` | `make/grime.py <folder>` |
| `textures/ground_marks.webp`, `ground_kind.png` (street paint, patches, puddles) | `make/ground.py <folder>`; the words on the road are drawn with the DejaVu Sans Bold font (free license) and are only a picture |
| every mesh | `kit/`, `plan/`, `street/` in code |
| the sky | `shaders/sky.gdshader` |
