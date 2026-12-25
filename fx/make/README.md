# Effect textures

Everything in `fx/tex/` is made here, by us: no outside pictures. Nothing in this folder ships with the game.

## The moving sheets (smoke, dust, fire, water)

`smoke.cpp` is a small 3D fluid solver (velocity on a 128-wide staggered grid with a multigrid pressure solve, density and heat on a grid twice as fine; the flame 64 and four times as fine, for longer tongues) with a renderer that looks at the cloud straight on and bakes how it is lit from six sides. `scenes.h` holds what is simulated, `pack.py` makes the sheets, `look.py` shows them lit the way the game lights them.

```bash
g++ -Ofast -march=native -fopenmp smoke.cpp -o smoke          # Linux, any recent g++
export OMP_WAIT_POLICY=PASSIVE
./smoke dust_burst dust.raw n=128                             # 1 to 8 minutes a sheet; n=64 for a quick try; seed=2 for another cloud
mkdir -p tex && python3 pack.py dust.raw dust_burst 256 256   # -> tex/dust_burst_a.png, _b.png   (numpy, scipy, pillow)
python3 look.py tex/dust_burst look.png kind=dust
python3 crowd.py crowd.png                                    # many of them at once: a collapse, a burning wreck, blasts, a wave down the street
```

| Sheet | How it was baked | For pack.py |
| --- | --- | --- |
| dust_burst, fireball | `n=128` | 256 256 |
| smoke_loop | `n=128 seed=3 roll=0.085 gust=0.14 fine=0.25 sigma=0.27 low=4 lump=10` | 256 256 |
| dust_wall | `n=128 gust=0.32 glen=20 spin=0.0055 erode=0.58` | 256 160 stretch=1 |
| flame_loop | `n=64 fold=4 cool=0.0085 lift=0.62 pinch=0.013 fine=0.4 gust=0.42 seed=3` | 256 384 stretch=1 hot=0.92 bend=1.5 foot=0.14 thin=0.45 |
| splash | `n=128` | 256 256 |

How to put them in the world:

| Sheet | Plays | Seconds | Quad, wide : tall | Where things are in the quad |
| --- | --- | --- | --- | --- |
| dust_burst | once | 1.2 to 2 for a puff, 4 to 7 for a collapse | 1 : 1 | it bursts from the middle; 0.28 of the quad wide at frame 0, 0.56 at frame 4, 0.8 at the end |
| fireball | once | 1.8 to 2.5 | 1 : 1 | it bursts from 0.44 up; the fire is out by frame 30 |
| smoke_loop | loops | 4 to 6 a round | 1 : 1 | round, may be turned any way |
| dust_wall | loops | 3.5 to 5 a round | 1.64 : 1 | the ground is 0.04 up; sink it a little, or fade it where it meets the street |
| flame_loop | loops | 1.6 to 2.2 a round | 0.73 : 1 | the foot is 0.04 to 0.10 up, where it fades in |
| splash | once | 1.6 to 2.2 | 1 : 1 | the water is 0.21 up; highest at frame 22 |

The biggest frame fills 0.92 of the quad, so quad = size of the cloud at its biggest / 0.92. Blend two frames (by the fraction of the frame number) and the motion is smooth at any speed.

Each sheet is 8 x 8 frames of 256 px, read left to right, top to bottom. The numbers are light, not colour: import them without sRGB. They are straight, not premultiplied, and run on past the edge of the cloud.

* `_a.png`: R lit from the right, G from the top, B from the back, A opacity
* `_b.png`: R lit from the left, G from the bottom, B from the front (the viewer's side), A heat, 0 to 1

To light a puff: turn the direction to the sun into the picture's own axes (right, up, towards the viewer), square each part, and use them as the weights of three of the six channels (right or left, top or bottom, front or back by the sign). A puff that is turned by an angle needs the sun turned the other way first. Add the sky: `0.45 * top + 0.55 * average of right, left, top, front`, a little of `bottom` for light off the street, and `gradient_heat.png` at `heat`, times 5 to 10.

## The stills

`python3 stills.py` makes all of them, `python3 stills.py crater_a chips` only some (`crater_a` makes its normal map too). Normal maps are OpenGL style (green is up).

* `flash` 2 x 2, already coloured from hot core to orange. (Sparks have no picture: `shaders/spark.gdshader` draws them, so they stay sharp at any size.)
* `chips` 4 x 4: R and G the normal, B how light the stone is. `glass` 4 x 4: R brightness, G the bright edge, B which way it leans, A.
* `ring`: R and G push outwards (for bending the air), B a sharp line, A the soft ring.
* `noise_tile` (tiles): R clouds, G round bumps, B ridges, A grain. `curl_tile` (tiles): RG a swirling flow, 0.5 is still.
* `crater`, `crack`, `chip`, `spike_hole`, `scorch`: marks for Decal nodes.
