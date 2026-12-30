--  Sources.Wylbur -- a stream in WYLBUR edit format: the fourth of Shmuel's
--  four kinds of source (sources.ads).
--
--  Here the numbers were never in the text. WYLBUR keeps each line's number
--  beside it, in thousandths, and compresses the text; the format is
--  RECFM=U blocks, as described in wylbur.py and wylbur.cls in the tools
--  repository (both written by Claude (Opus 5.5) for Shmuel, 9 December
--  2026, after G. Postpischil's (z"l) WDCOM and compression routines in
--  @SERVICE, CBT tape file 860):
--
--    a block: a halfword, the octets used, the halfword included; its high
--    bit on marks NIH format. Then the lines, none split across blocks:
--
--      +0  4  the line number; in NIH format the high five bits of the first
--             octet are flags: X'08' a 2-octet length, X'10' the text stored
--             raw, uncompressed
--      +4  1  the length of the stored text (2 octets with the NIH X'08')
--      +5     the stored text: groups of a octet bbbbnnnn, then n non-blank
--             octets, standing for b blanks and then those octets
--
--    The number has two forms. As a fullword it is the number times 1000:
--    12.345 is 12345. As a halfword pair it is the whole part, then the
--    thousandths: 1.000 is X'00010000'. A stream's numbers are read as
--    halfword pairs when every one has thousandths below 1000 and some has a
--    whole part; else as fullwords. The two agree below 1.000.
--
--  On a data set the blocks come from the data set; in a file they follow
--  one another, each delimited by its own used-octets halfword, which is what
--  this kind reads. The blanks are EBCDIC X'40', because the format is a
--  mainframe format and the octets are carried in as they were: translating
--  them is the code page service's work, not this kind's.
--
--  Written by Claude (Opus 5) for the zOS-clones project, 27 December 2026.

with Sources.Streamed;

with Members;

package Sources.Wylbur is

   type Handle (<>) is limited new Streamed.Base with private;

   --  Open a file of WYLBUR edit format blocks. Raises
   --  Sources.Streamed.Not_A_Stream when the path is not an ordinary file,
   --  and Sources.Malformed, naming the offset, when the blocks do not
   --  parse: a used count that does not fit the file, a line that runs past
   --  the end of its block, or a compression group that does not close.
   function Open (Path : String) return Handle;

   --  The same over a member's octets: a PDS member in WYLBUR edit format,
   --  which is how WYLBUR's own members are stored. From names the library,
   --  for the diagnostics.
   function Open_Member
     (Name  : String;
      Octets : String;
      Attr  : Members.Member_Attributes;
      From  : String) return Handle;

   overriding function Kind (S : Handle) return String;
   overriding function Cannot_Represent (S : Handle) return String;
   overriding function Fractional_Numbers (S : Handle) return Boolean;
   overriding function Has_Sequence_Numbers (S : Handle) return Boolean;
   overriding procedure Parse (S : in out Handle);

   --  Which number form the stream was read in: a caller writing it back
   --  writes the form it came in.
   type Number_Form is (Fullword, Halfword_Pair);
   function Form (S : Handle) return Number_Form;

   --  True when any block was in NIH format (the high bit of its used
   --  count), which "SET NIH" in the Wylbur project names.
   function Nih (S : Handle) return Boolean;

private

   type Handle is limited new Streamed.Base with record
      Numbers : Number_Form := Fullword;
      Is_Nih  : Boolean := False;
   end record;

end Sources.Wylbur;
