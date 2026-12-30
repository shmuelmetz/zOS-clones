# Font metrics

A font's metrics: how wide its text is, and how far it reaches above and
below the line. One file per font, named for the font with the suffix
`.fontmetrics`, read through the chain of the `fonts` library role
(`libraries.fonts=`, script-command.md section 2).

Written as a device description is, because a reader who has learnt one has
learnt the other: `name = value`, `#` to end of line a comment, nothing
defaulted.

| Field | What it says |
|---|---|
| `pitch` | `fixed` or `proportional` |
| `advance` | the width of one character, as a fraction of the size; fixed pitch only |
| `ascent` | how far the font reaches above the line, as a fraction of the size -- what `&$MAXA` names |
| `descent` | and below it -- `&$MAXD` |

Fractions of the size, so that one file serves every size a document sets: a
10-point Courier advances 6 points and a 12-point Courier 7.2, from the one
number 0.6.

Two are shipped. `Courier` is complete, and is the fixed-pitch base family a
PDF renderer will have. `Helvetica` is proportional, and is here to be
refused rather than guessed at: a proportional font's advances are per glyph,
and what file those are read from is still open (design.md section 5, item 3).
Its ascent and descent are answerable, so they are answered; asking it for an
advance is refused, naming the open question. A width invented here would be
a line laid out wrongly and no diagnostic anywhere.

Why this exists at all is design.md section 4.2: until 30 December 2026
nothing in this program could be asked how wide anything is, so the only
renderer the design could carry was a monopitch one.
