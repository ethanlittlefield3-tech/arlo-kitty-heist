# Where the city's assets come from

The meshes, the drawn surfaces and the street paint were made for this game by its own scripts. The
photographs come from [Poly Haven](https://polyhaven.com), which gives everything away under CC0 (free
for any use, no credit needed). They were cut, recolored and mixed by `make/`; the originals are not in
the repository.

| Files | Made by, or from |
| --- | --- |
| `textures/arch_alb.webp`, `arch_nrm.webp`, `arch_orm.webp` (28 surfaces) | `make/textures.py` and `make/photos.py`, from the photographs below; steel, carpet, leaves and tread plate are drawn |
| `sky/evening.exr` | `make/sky.py`, from Poly Haven `evening_road_01_puresky` |
| `textures/grime.png` | `make/grime.py <folder>` |
| `textures/cracks.png` (cracks in a part that is about to go) | drawn by `make/cracks.py <file>` |
| `textures/ground_marks.webp`, `ground_kind.png` (street paint, patches, puddles) | `make/ground.py <folder>`; the words on the road are drawn with the DejaVu Sans Bold font (free license) and are only a picture |
| `street/leaves.png` (twigs and fallen leaves) | drawn by `street/make_leaves.py` |
| `life/screens.png` (what the light screens show) | drawn by `life/make_screens.py` in the game's own lettering (`ui/type/`) |
| every mesh | `kit/`, `plan/`, `street/`, `roof/`, `life/`, `field/`, `far/` in code |

| Surface | Poly Haven picture (CC0) |
| --- | --- |
| concrete, board marks | `concrete_wall_008` |
| floor slabs, paving | `cracked_concrete_02` |
| ribbed panels | `concrete_panels` |
| broken concrete | `gravel_embedded_concrete`, `concrete_debris` |
| gravel, broken brick | `concrete_debris` |
| brick | `red_bricks_04` |
| sandstone blocks | `gravel_embedded_concrete` |
| asphalt | `worn_asphalt`, `asphalt_02` |
| corrugated sheet | `rusty_painted_metal` |
| painted metal | `blue_metal_plate` |
| rust | `rust_coarse_01` |
| roof tar | `bitumen` |
| dirt | `dirt_floor` |
| grass | `grass_ground` |
| plaster, old plaster | `white_stucco`, `damaged_plaster` |
| floor tiles, oak, linoleum, herringbone | `interior_tiles`, `oak_veneer_01`, `linoleum_brown`, `herringbone_concrete_tile_03` |
