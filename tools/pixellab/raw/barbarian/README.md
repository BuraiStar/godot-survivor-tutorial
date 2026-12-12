# Barbarian source art

Packed into `assets/characters/heroes/barbarian_anim/barbarian_sheet.png`
(cells 128x176; the 128x128 art sits 1 row down so his feet are 18 px under the
cell centre, like the ranger's).

- `spin_sheet_8f.png`: Cyclone full-body spin, 8 frames of 128x128, one per facing
  (E, SE, S, SW, W, NW, N, NE). Made with PixelLab 8-direction rotation from a
  flat-blade pose. Frames are lined up on his pivot, feet on row 105. Loop it.
- `spin_ring_fx_behind_8f.png` / `spin_ring_fx_front_8f.png`: the spiky slash ring,
  drawn in code, split into the part behind him and the part in front of him.
  The sheet's "spin" tag has them baked in (behind, body, front).
- The sheet's "quake" tag is the uppercut (skeleton-animated, 16 frames); Quake
  goes off on its frame 7, as the axe starts rising.
