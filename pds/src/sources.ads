--  Sources -- the abstract class: what a program reads, in its four kinds.
--
--  WHAT THIS IS. One member or one stream, opened for reading: the thing an
--  editor or a utility has in front of it. A source says what kind it is,
--  how many lines it has, what each line holds and what numbering it
--  carries. A holder of many members is a library (libraries.ads); this is
--  the one that was picked out of it.
--
--  WHY THERE ARE FOUR KINDS (Shmuel, 27 December 2026):
--
--    source
--        concatenation member
--        unsequenced stream
--        sequenced stream
--        wylbur stream
--
--  A source is read; a library (libraries.ads) is searched and has nothing
--  picked out; a concatenation (concatenations.ads) is an ordered list of
--  libraries and is not a library. This package is the class over the four
--  kinds, and each kind is a child package:
--
--    Sources.Member        a member of a concatenation
--    Sources.Unsequenced   a stream whose records carry no numbers
--    Sources.Sequenced     a stream whose records carry a sequence number in
--                          a fixed column range -- the number is part of the
--                          record image, and is taken out of the text
--    Sources.Wylbur        a stream in WYLBUR edit format, where the numbers
--                          are stored out of the text, in thousandths, and
--                          the text is compressed
--
--  What the three stream kinds differ in is numbering, so numbering belongs
--  to the class: every source answers Line_Count, Line_Text and Numbered, and
--  a numbered one answers Line_Number as well. A caller that does not care
--  reads the text and ignores the numbers; one that renumbers, or must write
--  the numbers back where they were, asks.
--
--  Line numbers are kept in THOUSANDTHS throughout, because WYLBUR's are
--  fractional (1.000, 12.345) and a sequence number in columns is a whole
--  number: 12 345 stands for 12.345, and 12 000 for sequence number 12. One
--  type for both means a renumber, a range and a comparison are written once.
--
--  Written by Claude (Opus 5) for the zOS-clones project, 27 December 2026.

with Members;

package Sources is

   type Source is limited interface;
   type Source_Access is access all Source'Class;

   --  Line numbers in thousandths: 1.000 is 1_000, and 99999.999 is
   --  99_999_999, which is WYLBUR's largest (@SERVICE's fullword form).
   --
   --  The range holds an ISPF sequence field as well, which is where it
   --  ends: eight digits of WHOLE lines, so 99_999_999 lines, so
   --  99_999_999_000 thousandths. Until 30 December 2026 the range stopped
   --  at WYLBUR's largest, and a member numbered above 99_999 -- legal in a
   --  field pds/REQUIREMENTS.md lists as supported, and ordinary in a
   --  generated member -- ended the run with CONSTRAINT_ERROR in
   --  sources-line_stores.adb at the multiplication by 1000, rather than
   --  being read or refused with a diagnostic. framework.md section 4.1
   --  settles which way to fix it: "Line numbers are kept in thousandths
   --  throughout ... One type for both means a renumber, a range and a
   --  comparison are written once", so the one type holds both ranges.
   type Line_Number is range 0 .. 99_999_999_000;
   No_Number : constant Line_Number := 0;

   --  "iiii.fff", as WYLBUR shows a line number, and "none" for No_Number:
   --  no number is not the number zero, and a caller must not print one for
   --  the other (see Sequence_Number_Of below).
   function Image (N : Line_Number) return String;

   --  "iiii.fff" or "iiii" -> thousandths. Raises Not_A_Number, naming the
   --  text, for anything else.
   function Value (S : String) return Line_Number;

   --  Which kind this is: "concatenation member", "unsequenced stream",
   --  "sequenced stream", "wylbur stream".
   function Kind (S : Source) return String is abstract;

   --  What it is called: the member name, or the stream's file name.
   function Name (S : Source) return String is abstract;

   --  What its storage cannot represent, so that a caller about to write
   --  can say what will be lost rather than guess. "" when nothing is lost.
   function Cannot_Represent (S : Source) return String is abstract;

   --  What is known about it: statistics, record format and length, code
   --  page and where that came from.
   function Attributes (S : Source) return Members.Member_Attributes
     is abstract;

   --  The octets as its storage has them, undivided and unconverted: no code
   --  page conversion here, that being the record I/O service's work.
   function Content (S : Source) return String is abstract;

   --  The lines. A line never carries its own number in the text: a
   --  sequenced stream's number is taken out of the record image, and a
   --  WYLBUR stream's was never in it.
   function Line_Count (S : Source) return Natural is abstract;
   function Line_Text (S : Source; Index : Positive) return String
     is abstract;

   --  TWO NUMBERS, and they are not the same thing (Shmuel, 28 December
   --  2026: "figuring out a sequence # not stored is magic. that's in
   --  contrast to physical line #").
   --
   --  The PHYSICAL LINE NUMBER is where a line sits: the first record is 1,
   --  the second 2. It is derived from the source as it stands, so it is
   --  always there, nothing stores it, and it changes the moment a line is
   --  inserted or deleted. ISPF shows it when NUM is OFF, and a range or a
   --  destination in a command means it.
   function Physical_Line (S : Source'Class; Index : Positive)
      return Positive;

   --  The SEQUENCE NUMBER is a datum: ISPF's, stored in the record's
   --  sequence field; WYLBUR's, stored beside the text. It survives
   --  insertion and deletion, which is what it is for -- and where it was
   --  never stored there is none, and none can be worked out. A source that
   --  stores none answers No_Number, and no caller may read that as zero or
   --  fill it in from the position: that would be inventing a datum.
   function Has_Sequence_Numbers (S : Source) return Boolean is abstract;
   function Sequence_Number_Of (S : Source; Index : Positive) return Line_Number
     is abstract;

   --  The code page the source is in, "" where none is known, and the
   --  question a caller asks before applying the installation default and
   --  saying that it did (framework.md 4.1).
   function Code_Page (S : Source'Class) return String;
   function Code_Page_Unknown (S : Source'Class) return Boolean;

   --  Raised when a line is asked for past the end. Text: how many lines
   --  there are and which was asked for.
   No_Such_Line : exception;

   --  Raised by Value for text that is not a line number. Text: the text.
   Not_A_Number : exception;

   --  Raised when a stream's stored form does not parse: a WYLBUR block that
   --  is not one, a sequence field that is not digits. Text says where.
   Malformed : exception;

end Sources;
