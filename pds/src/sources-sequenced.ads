--  Sources.Sequenced -- a stream whose records carry a sequence number in a
--  fixed column range: the third of Shmuel's four kinds of source
--  (sources.ads).
--
--  The number is part of the record image, as ISPF, IEBUPDTE and the
--  compilers see it: columns 73 to 80 of an 80-octet record, or 1 to 6 in
--  COBOL's old form. So two things follow, and this kind does both:
--
--    * the number is taken OUT of the text. A caller asking for a line gets
--      the statement, not the statement plus its number: numbering is the
--      source's business, and a line's text must not change meaning when the
--      numbers are renumbered or dropped.
--    * the number is a whole number, so it is kept as thousandths with no
--      fraction (sequence number 12 is 12_000), the same type a WYLBUR
--      stream's 12.345 uses.
--
--  Which columns hold the number is the caller's to say, because nothing in
--  the octets can tell: 73 to 80 is the default, being what a FB 80 data set
--  with sequence numbers has. A record shorter than the field is numberless,
--  not an error, since the last record of a file is often short. A field
--  that is not digits, and not all blank, raises Malformed naming the line:
--  reading a wrong column range silently as data would be worse.
--
--  Written by Claude (Opus 5) for the zOS-clones project, 27 December 2026.

with Sources.Streamed;

with Members;

package Sources.Sequenced is

   type Handle (<>) is limited new Streamed.Base with private;

   --  The columns a sequence number is in, 1-based and inclusive. There is
   --  no default pair, by Shmuel's correction of 28 December 2026 ("sequnce
   --  #: do you believe in magic?"): a reader either knows where the field
   --  is, from what the member records (sources-opening.ads), or is told; it
   --  never assumes columns 73 to 80 because they are the usual ones. A
   --  wrong guess reads data as a number and numbers as data.
   subtype Column is Positive range 1 .. 32_767;

   --  The width of an ISPF sequence field: eight characters (Shmuel,
   --  25 December 2026, "member may have 8 character sequence #"). It is
   --  here for a caller that must say how wide a field it is making, not as
   --  a default for reading one.
   Sequence_Width : constant := 8;

   --  Open a file as a sequenced stream, saying which columns hold the
   --  number. Raises Sources.Streamed.Not_A_Stream when the path is not an
   --  ordinary file, Constraint_Error when Last is before First, and
   --  Sources.Malformed when a sequence field is neither digits nor blank.
   --  Level_Last ends the field where its last two columns hold the line's
   --  modification level, as a standard field in a member WITH statistics
   --  does: the number is First .. Last, the level the two columns after it,
   --  and the whole field comes out of the text. 0, the default, is a field
   --  of digits alone -- a member with no statistics, a COBOL field, or a
   --  caller that named columns itself.
   function Open (Path       : String;
                  First      : Column;
                  Last       : Column;
                  Level_Last : Natural := 0) return Handle;

   --  The same over a member's octets: a member whose records carry a
   --  sequence field. From names the library, for the diagnostics.
   function Open_Member
     (Name       : String;
      Octets     : String;
      Attr       : Members.Member_Attributes;
      From       : String;
      First      : Column;
      Last       : Column;
      Level_Last : Natural := 0) return Handle;

   overriding function Kind (S : Handle) return String;
   overriding function Cannot_Represent (S : Handle) return String;
   overriding function Fractional_Numbers (S : Handle) return Boolean;
   overriding function Has_Sequence_Numbers (S : Handle) return Boolean;
   overriding procedure Parse (S : in out Handle);

   --  The columns this stream's numbers are in, for a caller writing it
   --  back: the field must go back where it came from.
   function First_Column (S : Handle) return Column;
   function Last_Column (S : Handle) return Column;

private

   type Handle is limited new Streamed.Base with record
      From : Column := 1;
      To   : Column := 1;
      --  Where the field ends when its last two columns hold the line's
      --  modification level; 0 where the field is the number alone.
      Level_To : Natural := 0;
   end record;

end Sources.Sequenced;
