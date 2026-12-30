--  font_metrics.ads -- how wide a run of text is, and how far it reaches
--  above and below the line (design.md section 4.2).
--
--  Until 30 December 2026 nothing in this program could answer that. The
--  device gave a list of font names and the active environment held which was
--  current, and composition counted characters -- which is a width only where
--  every character has the same one. Shmuel named it for what it was: a
--  design flaw, not a renderer not yet written, because a model in which
--  width cannot be asked for can carry no renderer but a monopitch one.
--
--  Whose question it is: the engine's. It asks this service, and a renderer
--  asks the same service, so what was composed and what is drawn agree by
--  construction rather than by two tables kept in step by hand. A renderer
--  never answers the engine (design.md section 4.1).
--
--  What a font the chain has no metrics for gets: a refusal naming the font
--  and each part of the chain searched. Never another font's numbers, which
--  would lay out a document that cannot be printed.
--
--  Written by Claude (Opus 5) for the zOS-clones project, 30 December 2026.

with Ada.Containers.Indefinite_Ordered_Maps;
with Ada.Strings.Unbounded;  use Ada.Strings.Unbounded;
with Devices;

package Font_Metrics is

   Metrics_Error : exception;

   --  The engine's measurements are the device's: one fixed-point size and
   --  one unit, so that a page is 8.5 inches and never 8.499999.
   subtype Measurement is Devices.Measurement;
   subtype Amount      is Devices.Amount;
   subtype Unit_Kind   is Devices.Unit_Kind;

   type Metrics is limited private;

   --  Open against the chain of the fonts library role (script-command.md
   --  section 2), the parts in the order searched. A name in more than one
   --  part is the first part's, as it is for a device description.
   procedure Open (These : out Metrics; Chain : Devices.Search_Path);

   function Known       (These : Metrics; Font : String) return Boolean;
   function Fixed_Pitch (These : Metrics; Font : String) return Boolean;

   --  How wide this text is in this font at this size. A run and not a
   --  character, because the width of a run is not always the sum of its
   --  characters' widths: a combining mark advances nothing, a cluster is one
   --  advance however many characters it holds, and a kerning pair is
   --  narrower than its two members. A per-character interface would have had
   --  every caller rebuilding that, each slightly differently.
   --
   --  Of_Text is UTF-8. The cluster rule it follows is the specification's
   --  own cell rule for now (device-description.md section 2): a combining
   --  mark takes none, an East Asian W or F takes two, everything else one.
   --  That is exact for a fixed-pitch font and is what the text renderer
   --  needs; a proportional font needs the real advances, which is what
   --  Open reads where the chain carries them.
   function Advance (These   : Metrics;
                     Font    : String;
                     Size    : Measurement;
                     Of_Text : String) return Measurement;

   --  What &$MAXA and &$MAXD name (design.md section 1.2.4, Table 22): the
   --  maximum ascender and descender of the font, which a document may read
   --  and which nothing in this program could answer before.
   function Ascent  (These : Metrics; Font : String; Size : Measurement)
                     return Measurement;
   function Descent (These : Metrics; Font : String; Size : Measurement)
                     return Measurement;

   --  How many cells a run of text occupies, by the specification's rule.
   --  This is here and not in a renderer because it is the one measurement a
   --  line device needs and the rule is the same for every caller; it needs
   --  no font, which is why it takes none.
   function Cells (Of_Text : String) return Natural;

   --  A cell becomes a length exactly where a fixed-pitch font says what one
   --  cell is wide. Everywhere else the conversion does not exist, and asking
   --  for it is refused naming both units -- a line device has no font, so a
   --  length in cells is a length in cells and converts to nothing.
   function Cell_Width (These : Metrics; Font : String; Size : Measurement)
                        return Measurement;

   --  What the chain gave, for a report and for a diagnostic: the file each
   --  font's metrics were read from.
   function Font_Count (These : Metrics) return Natural;
   function Font_Name  (These : Metrics; N : Positive) return String;
   function Origin     (These : Metrics; Font : String) return String;

private

   type Font_Facts is record
      Fixed        : Boolean := False;
      One_Cell     : Amount := 0.0;   --  per point of size, where Fixed
      Ascent_Part  : Amount := 0.0;   --  per point of size
      Descent_Part : Amount := 0.0;   --  per point of size
      Read_From    : Unbounded_String;
   end record;

   package Font_Maps is new Ada.Containers.Indefinite_Ordered_Maps
     (Key_Type => String, Element_Type => Font_Facts);

   type Metrics is limited record
      Fonts   : Font_Maps.Map;
      Chain   : Unbounded_String;
      Opened  : Boolean := False;
   end record;

end Font_Metrics;
