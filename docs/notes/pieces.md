# The pieces as things to draw

Each kubb, the king and a baton is one block of wood, and its paint is a picture on that one
surface (Jamie, 2026-12-04, after the Vision Pro drew a kubb as a box with painted slabs laid
over it: "the king is one piece of wood and it might be painted"). The models live in the
engine so every client, and any later 3D one, draws the same pieces ("assume there are other
real 3D users in the future so the models themselves should be in the engine").
`core/pieces.lua` holds them; `session/pieces.lua` serves them (docs/SESSION.md "Pieces").

## Shape

- **Kubb and king**: the body's box (core/body.lua `kinds`), its four long edges chamfered
  `body.tune.bevelSize` (7 mm, the owner's photographs; the faithful tune plays the same
  chamfer), its two ends' edges eased 1.5 mm (`pieces.ease`, drawn only: the engine's box
  keeps square ends). The model is drawn chamfered whether or not a tune plays the bevel.
- **Baton**: the body's 30 cm by 4.4 cm, a solid cylinder whose flat ends have a rim rounded
  `body.tune.batonRim` (7 mm), never a capsule's dome or a sharp cut.
- One closed mesh each, flat faces on a block (crisp chamfers), smooth round a baton. The
  test (`tests/lua/test_pieces.lua`) holds each to the body's extent, wound outward and
  closed, every edge met once the other way: so no second solid can be laid over it.

## Paint

The sets, the king's marks and the team ring are the web's drawing (src/render/palette.js
`SETS`, `KING_MARK`; world.js `tune`, `drawBox`, `drawKing`, `setDetail`), the reference,
as regions on the picture. Each of a block's four sides is painted alike, as the web paints
each face. The king's crown is paint: two V notches in the top of each side in the king's
mark, the head in the set's crown colour, the top flat as the engine's box is.

A scene's own look stays the client's: Techno's lit edges, Black & White's ink, Camping's
glowing pieces, Mars's paler wood. A 3D client paints those on the same picture (the
chamfers are each side's first and last strip of s).
