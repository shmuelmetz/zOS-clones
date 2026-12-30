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

   --  A LINE NUMBER IS A UNION OF THREE STATES (Shmuel, 30 December 2026:
   --  "do you grok unions"). A line has no number, or a whole number, or a
   --  fractional one, and which it is governs what may be done with it and
   --  how it is written. Held as one scalar, with the scheme kept somewhere
   --  else, the type admitted two renderings that cannot be right, and both
   --  were written: no number shown as 0.000, and an ISPF number shown as
   --  100.000. A comment forbidding the first and a predicate on the source
   --  for the second are not the same as a type in which neither can be
   --  said.
   --
   --    * Absent     -- the line has no number of its own. There is no
   --                    value to read, so none can be read as zero, and no
   --                    caller can fill one in from the position.
   --    * Whole_Lines -- ISPF's and IEBUPDTE's: digits in columns of the
   --                    record, where a fraction cannot be written. Shown
   --                    as "100".
   --    * Fractional  -- WYLBUR's: kept beside the text, which is what lets
   --                    a line go between two that are next to each other.
   --                    Shown as "12.345".
   --
   --  The two numbered states keep thousandths, so a renumber, a range and
   --  a comparison are still written once (framework.md section 4.1): a
   --  whole number is thousandths with no fraction, and the schemes compare
   --  with each other without conversion.
   type Scheme is (Absent, Whole_Lines, Fractional);

   --  Eight whole digits in thousandths: the widest any scheme here writes
   --  (framework.md section 4.1, with the citations). An ISPF standard
   --  field with no statistics is "8 digits, right-justified", and
   --  IEBUPDTE's SEQFLD is eight characters too.
   Largest_Whole_Lines : constant := 99_999_999;
   type Thousandths is range 0 .. Largest_Whole_Lines * 1000;

   type Line_Number (Of_Scheme : Scheme := Absent) is record
      case Of_Scheme is
         when Absent =>
            null;
         when Whole_Lines | Fractional =>
            Count : Thousandths;
      end case;
   end record;

   --  Order, for a caller inserting a line between two others. Comparing a
   --  line that has no number raises No_Number_Held, since there is nothing
   --  to order it by. Equality is the thousandths: a whole 100 and a
   --  fractional 100.000 are the same line written two ways, and a line
   --  with no number equals only another with none.
   --
   --  They are declared here, directly under the type, because an operator
   --  must come before anything that freezes it -- and No_Number, being a
   --  constant of the type, freezes it.
   function "<" (A, B : Line_Number) return Boolean;
   function ">" (A, B : Line_Number) return Boolean;
   overriding function "=" (A, B : Line_Number) return Boolean;

   --  No number at all. A line that has one is made with Whole or Fraction,
   --  so there is no sentinel value inside the range to mistake for a line
   --  numbered zero -- which is itself a line number, and a real one.
   No_Number : constant Line_Number := (Of_Scheme => Absent);


   --  A whole number, as a scheme that keeps the number in columns has it:
   --  Whole (100) is line 100. Raises Not_A_Number, naming the number, past
   --  Largest_Whole_Lines.
   function Whole (Lines : Natural) return Line_Number;

   --  A fractional number, as WYLBUR has it, in thousandths: Fraction
   --  (12_345) is 12.345. The argument is Thousandths and not Natural
   --  because eight whole digits in thousandths is past Natural'Last where
   --  Natural is 32 bits -- the type can hold a number the argument could
   --  not carry.
   function Fraction (In_Thousandths : Thousandths) return Line_Number;

   function Has_Number (N : Line_Number) return Boolean is
     (N.Of_Scheme /= Absent);

   --  The thousandths, for arithmetic and for a caller that must store the
   --  number in a format of its own. Raises No_Number_Held for a line that
   --  has none: there is nothing to convert, and 0 would be a line number.
   function In_Thousandths (N : Line_Number) return Thousandths;
   No_Number_Held : exception;

   --  The number as its own scheme writes it -- "100", "12.345" -- and
   --  "none" where there is none. No source is consulted and no caller
   --  chooses: the number carries which form it is.
   function Image (N : Line_Number) return String;

   --  A LINE's modification level: the two digits ISPF writes beside the
   --  number in a statistics-bearing standard field, which "reflects the
   --  modification level of the member when the line was created or last
   --  changed" (z/OS ISPF Edit and Edit Macros, SC19-3621-70). It is the
   --  line's own datum and not the member's -- the member's level is in its
   --  statistics, and the two are different numbers.
   --
   --  00 IS a level, so it cannot stand for the absence of one. The level is
   --  a union of the two states for the same reason the line number is one
   --  (above): until 30 December 2026 it was a range of 0 .. 100 with 100 --
   --  not a level at all -- kept inside the type as the sentinel for "none
   --  recorded", which is a convention around the type rather than the type.
   type Level_Number is range 0 .. 99;

   type Modification_Level (Recorded : Boolean := False) is record
      case Recorded is
         when False =>
            null;
         when True =>
            Level : Level_Number;
      end case;
   end record;

   No_Level : constant Modification_Level := (Recorded => False);

   --  A level that was recorded: Level_Of (0) is level 00, which is a level.
   function Level_Of (L : Level_Number) return Modification_Level is
     ((Recorded => True, Level => L));

   --  "01", as ISPF writes it, and "none" where none was recorded.
   function Image (L : Modification_Level) return String;

   --  "iiii" -> a whole number, "iiii.fff" -> a fractional one. The TEXT
   --  says which scheme it is in, which is how a user means it: somebody who
   --  types 12.345 is writing a WYLBUR number, and somebody who types 12 is
   --  writing a whole one. Raises Not_A_Number, naming the text, for
   --  anything else.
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

   --  The line's modification level, No_Level where none was recorded --
   --  which is every line of a source whose numbering has no level field:
   --  WYLBUR keeps its numbers beside the text and no level with them, and a
   --  standard field in a member with no statistics is eight digits of
   --  number with no room for one. A level is READ AND KEPT rather than
   --  dropped, because a renumber that wrote digits over those two columns
   --  would destroy what ISPF recorded, and nothing here discards a datum
   --  somebody else stored (framework.md section 4.1).
   function Modification_Level_Of (S : Source; Index : Positive)
      return Modification_Level is abstract;

   --  How wide this source's numbers are when shown, so that a LISTING can
   --  put a line with no number in the same column as the numbers around it.
   --  The number itself says which form it is in (Image); what it cannot say
   --  is how wide the field it came out of was, and that is the source's.
   function Number_Width (S : Source) return Positive is abstract;

   --  A line's number as a listing shows it: Image of the number, or dots of
   --  this source's width where the line has none. Every caller that lists
   --  lines wants this.
   function Shown (S : Source'Class; Index : Positive) return String;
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
