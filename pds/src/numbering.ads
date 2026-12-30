--  Numbering -- which numbering a member or stream carries, and where.
--
--  WHAT THIS IS. The kinds of line number a member may carry -- none, in
--  columns of the record, or standard sequence numbers -- and where in the
--  record each kind sits, so that a reader can strip them and a writer can
--  keep them. The kind is recorded with the member, never guessed from the
--  octets.
--
--  WHY IT IS PART OF THIS PROJECT (Shmuel, 28 December 2026): "part of the
--  original simulated pds requirements
--  was support ispf and wylbur numbering." This package is that requirement's
--  one home: everything either system knows about where a number lives is
--  here, so that no reader works it out again and none of them disagree.
--
--  ISPF numbering, from ISPF Edit's NUMBER command:
--
--    STD    the standard field. For records of fixed length it is the LAST
--           eight columns of the record -- 73 to 80 of an 80-octet record --
--           and for records of variable length the FIRST eight. That is why
--           the record format is needed to answer where the field is: the
--           same NUM STD means different columns on a FB and a VB data set.
--    COB    the COBOL field, columns 1 to 6, whatever the record format.
--    STD COB  both fields, kept together.
--
--  Both are whole numbers, part of the record image, and ISPF keeps the
--  setting with the data set rather than in the records: a member is
--  numbered or not, and that is remembered. So the simulated PDS records it
--  in the member's entry, beside the statistics.
--
--  WYLBUR numbering is not in the record at all: WYLBUR keeps each line's
--  number beside it, in thousandths, so a WYLBUR-numbered member is read by
--  the WYLBUR kind (sources-wylbur.ads) and no columns are involved.
--
--  Written by Claude (Opus 5) for the zOS-clones project, 28 December 2026.

with Members;

package Numbering is

   --  The kind itself is in the data model, because a member carries it
   --  (members.ads); this package says where the number sits.
   subtype Kind is Members.Numbering_Kind;

   use all type Members.Numbering_Kind;

   --  Does this kind put its number in the record image, in columns?
   function In_The_Record (K : Kind) return Boolean is
     (K in ISPF_Standard | ISPF_Cobol | ISPF_Both);

   --  A field: the columns a number lives in, 1-based and inclusive.
   type Field is record
      First : Positive := 1;
      Last  : Positive := 1;
   end record;

   --  Where the standard field is, given the record format and length, and
   --  where the COBOL field is. Raises Unknown_Placement when the record
   --  format is not known and the kind needs it: for STD the answer depends
   --  on it, and guessing would put the number over the data.
   --
   --  The field is eight columns wide either way; what sits in them depends
   --  on whether the member carries statistics (framework.md section 4.1,
   --  "ISPF and WYLBUR numbering"; z/OS ISPF Edit and Edit Macros,
   --  SC19-3621-70). With statistics the number is six digits and the last
   --  two columns are the modification level of the line; with none the
   --  whole eight are the number. Number_Field answers with the number's own
   --  columns, so a reader takes 00040002 as line 400 at level 02 and not as
   --  line 40_002, which is a different line and not merely a larger one.
   function Standard_Field (Format : Members.Record_Format;
                            Length : Natural) return Field;

   --  The columns of the number inside the standard field, and the columns
   --  of the modification level beside it. Level_Field'Length is 0 -- First
   --  past Last -- where the member has no statistics and there is no level.
   function Number_Field (Format          : Members.Record_Format;
                          Length          : Natural;
                          With_Statistics : Boolean) return Field;
   function Level_Field (Format          : Members.Record_Format;
                         Length          : Natural;
                         With_Statistics : Boolean) return Field;

   --  How wide the number is in each scheme, for a caller that renders one:
   --  six digits in a statistics-bearing standard field and in a COBOL
   --  field, eight in a standard field without statistics.
   Standard_Digits_With_Statistics : constant := 6;
   Standard_Digits_Without        : constant := 8;
   Cobol_Digits                   : constant := 6;
   Level_Digits                   : constant := 2;

   function Cobol_Field return Field is (Field'(First => 1, Last => 6));

   --  The field of a kind that has one. For ISPF_Both this is the standard
   --  field; the COBOL field is Cobol_Field. Raises Constraint_Error for a
   --  kind with no field at all (Unnumbered, Wylbur): ask In_The_Record
   --  first.
   function Field_Of (K      : Kind;
                      Format : Members.Record_Format;
                      Length : Natural) return Field;

   --  For the entry file and the commands: "none", "std", "cob", "stdcob",
   --  "wylbur", and back. Value raises Unknown_Numbering, naming the text.
   function Image (K : Kind) return String;
   function Value (S : String) return Kind;

   --  Raised by Standard_Field and Field_Of when the record format is not
   --  known. Text says which kind was asked for and what is missing.
   Unknown_Placement : exception;

   --  Raised by Value. Text: the text, and what is accepted.
   Unknown_Numbering : exception;

end Numbering;
