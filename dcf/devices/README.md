# The shipped device descriptions

The descriptions this project ships, as the `Devices` library of
[device-description.md](../device-description.md) section 3. A site's own
descriptions go in front of these in the chain; nothing here has to be edited
to correct a device a shop actually has.

| File | Class | For |
|---|---|---|
| `base-page.dev` | page | the base the page descriptions start from; not meant to be named directly |
| `letter.dev` | page | US letter, portrait |
| `letter-landscape.dev` | page | US letter, landscape |
| `a4.dev` | page | ISO A4, portrait |
| `a4-landscape.dev` | page | ISO A4, landscape |

The line devices section 6 of the specification names -- `base-line`, `text`,
`terminal`, `1403` -- are not here yet. The `1403` wants the original's table
transcribed, and the other three wait on the text renderer being built rather
than specified.

**A landscape page is a rotation, not a swapped sheet.** `rotation = 90` is
how the specification describes landscape (section 2.1), so the sheet keeps
its own measurements and the text is placed across it. A description that
swapped `page-width` and `page-length` instead would describe a different
sheet, and a printer loaded with letter paper would be asked for one 11 inches
wide.

## Two things these files raise, and neither is settled

**`code-page` is not stated here.** The field's own definition is "the page
the output is written in, **where the renderer writes octets**", and a PDF
renderer does not write text octets in a code page: it writes PDF syntax and
glyphs encoded by the font. Section 4's rule is that nothing is defaulted and
a required field missing is refused, so whether a page device must state
`code-page` has to be decided -- the reading taken here is that the field's
own qualifier limits it to devices whose renderer writes text in a page, and
these descriptions omit it. If that reading is wrong, these five files each
gain a line and the specification should say so plainly.

**The font list has no stated syntax.** `fonts = Times-Roman, Helvetica,
Courier` names the three PDF standard families, which is enough for a basic
description, but the specification does not say how a font is named, whether
a size belongs in the list, or how the document's font numbers map onto it.
Shaping is open too (design.md section 5). The names here are the PDF base
fonts and will be whatever that question settles.
