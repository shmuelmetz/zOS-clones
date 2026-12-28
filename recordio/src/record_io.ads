--  record_io.ads -- the shared record I/O service: a member's octets read as
--  records, and records written back as octets (framework.md section 4.1,
--  "Record I/O (RECFM, LRECL, line ends)").
--
--  Written with LLM assistance from Claude (Opus 5) for Seymour J. Metz
--  (Shmuel), 28 December 2026. License: MIT, with the repository.
--
--  WHY THIS IS NOT THE SOURCES FAMILY. A source presents LINES, split on the
--  line ends a text file uses; this presents RECORDS, as a record format and
--  a record length define them. On z/OS they are the same thing seen from
--  two sides, and the difference shows the moment a record holds an octet
--  that happens to be a line end: a record of eighty octets is eighty octets
--  whatever is in them. A service that split on content would corrupt binary
--  members, and padding is also a record question and never a line question.
--
--  WHAT IT WILL NOT DO (framework.md section 2, and the recorded-versus-
--  derived rule of pds/REQUIREMENTS.md):
--
--  * It does not guess a format or a length. Both are recorded, by whoever
--    recorded them; asked to read records with neither, it says so.
--  * It does not convert on its own. Octets are octets until a caller hands
--    over a code page from the shared service, and then conversion goes
--    through that page and nowhere else.
--  * It substitutes nothing. An octet the page leaves undefined is reported,
--    with its position, rather than replaced by a question mark or U+FFFD.
--  * It pads with a space taken from the page, not with a constant: a fixed
--    record in EBCDIC pads with X'40' and in Latin-1 with X'20' because that
--    is where the space is, not because this package knows those numbers.

with Code_Pages;

package Record_IO is

   subtype Octet is Code_Pages.Octet;
   type Octets is array (Positive range <>) of Octet;

   --  The record format, as RECFM records it. Blocking is not here: a block
   --  is how records are written to a device, and the working form has no
   --  devices -- what a caller gets is the records, whether the original
   --  wrote them blocked or not. Spanned records are not supported yet, and
   --  say so rather than being read wrongly.
   type Format is
     (Fixed,       --  F and FB: every record is Length octets
      Variable,    --  V and VB: each record carries a four-octet descriptor
      Undefined);  --  U: no record structure; the whole member is one record

   --  A reader over a member's octets. Unconstrained: it holds the spans it
   --  found, so the member is parsed once and asked many times.
   type Reader (<>) is limited private;

   --  Parse Data as records. Length is the record length -- the only length
   --  for Fixed, the maximum for Variable, ignored for Undefined.
   --
   --  Raises No_Length where a format that needs one is given none,
   --  Short_Record where the octets do not divide into whole records, and
   --  Malformed where a descriptor word does not make sense.
   function Open (Data : Octets; F : Format; Length : Natural) return Reader;

   function Count (R : Reader) return Natural;
   function Format_Of (R : Reader) return Format;
   function Length_Of (R : Reader) return Natural;

   --  A record's octets, exactly as they are in the member: for Variable the
   --  descriptor word is not part of the record, because it describes the
   --  record rather than belonging to it.
   function Record_Octets (R : Reader; Index : Positive) return Octets;

   --  The length of a record. For Fixed this is Length for every record; for
   --  Variable it is what that record's descriptor says.
   function Record_Length (R : Reader; Index : Positive) return Natural;

   ------------------------------------------------------------------
   --  Writing
   ------------------------------------------------------------------

   --  Records to write: their octets one after another, and how long each
   --  one is. No pointers, so a caller can build them on the stack and this
   --  package never holds a reference to anybody's storage.
   type Lengths is array (Positive range <>) of Natural;

   --  Lay records out as a member of this format and length. Items holds the
   --  records' octets concatenated, Sizes how many octets each takes, and
   --  the two must agree: Sizes'Length records whose sizes add up to
   --  Items'Length. Fixed records are padded to Length with Pad -- which a
   --  caller takes from its code page, see Space_In -- and a record longer
   --  than Length raises Too_Long, naming the record and both lengths,
   --  rather than being truncated.
   function Build
     (Items  : Octets;
      Sizes  : Lengths;
      F      : Format;
      Length : Natural;
      Pad    : Octet) return Octets;

   --  The space in a page, for padding. This is the one place a caller
   --  should get a pad octet: asking the page keeps X'40' and X'20' out of
   --  the code. Raises Code_Pages.Not_Represented where a page has no space,
   --  which would be a broken page rather than a caller's mistake.
   function Space_In (P : Code_Pages.Page_Access) return Octet;

   ------------------------------------------------------------------
   --  Text, through the code page service and only through it
   ------------------------------------------------------------------

   --  A record's octets as UTF-8 text, converted through P. Raises
   --  Undefined_Octet, naming the octet, its position and the page, where
   --  the page leaves one undefined: this service substitutes nothing.
   function Text (P : Code_Pages.Page_Access; Data : Octets) return String;

   --  Ask before converting, where a caller would rather report than fail:
   --  the position of the first octet the page leaves undefined, or 0.
   function First_Undefined
     (P : Code_Pages.Page_Access; Data : Octets) return Natural;

   --  UTF-8 text back to a record's octets, through P. Raises
   --  Code_Pages.Not_Represented, naming the code point and the page, rather
   --  than dropping or transliterating a character.
   function Octets_Of
     (P : Code_Pages.Page_Access; Text : String) return Octets;

   ------------------------------------------------------------------

   --  Text: the format named, and that it needs a record length.
   No_Length : exception;

   --  Text: how many octets are left over, the record length, and how many
   --  whole records were read before them.
   Short_Record : exception;

   --  Text: what the descriptor word says and why it cannot be right.
   Malformed : exception;

   --  Text: which record, its length, and the length allowed.
   Too_Long : exception;

   --  Text: the octets given and the sizes' total. Raised by Build when the
   --  two do not describe the same records.
   Inconsistent : exception;

   --  Text: the octet, its position in the record, and the page's name.
   Undefined_Octet : exception;

   --  Text: which record was asked for and how many there are.
   No_Such_Record : exception;

   --  Text: what was asked for, and that it is not written yet. A spanned
   --  record crosses a block boundary, and the working form has no blocks;
   --  reading one as unspanned would silently truncate, so it is refused.
   Not_Supported : exception;

private

   --  Where a record sits in the member's octets, and how long it is: the
   --  member is parsed once into these.
   type Span is record
      First  : Positive;
      Length : Natural;
   end record;

   type Span_Array is array (Positive range <>) of Span;

   type Reader (Data_Length : Natural; Records : Natural) is limited record
      Data   : Octets (1 .. Data_Length);
      Spans  : Span_Array (1 .. Records);
      Layout : Format := Fixed;
      Size   : Natural := 0;
   end record;

end Record_IO;
