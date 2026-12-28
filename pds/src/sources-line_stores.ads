--  Sources.Line_Stores -- the lines of a source, with their numbers.
--
--  Every kind of source ends with the same thing in hand: a list of lines,
--  each with a number or No_Number. Holding that list, answering for it, and
--  splitting text on line ends are the same work whatever the kind, so they
--  are written once here and each kind keeps a Store.
--
--  The line ends recognized are LF, CR LF and a lone CR, because a stream
--  may have been written on any of the platforms of framework.md 5.1 and a
--  file carried between them keeps the ends it was written with. A final
--  line end does not make an empty last line.
--
--  Written by Claude (Opus 5) for the zOS-clones project, 27 December 2026.

package Sources.Line_Stores is

   type Store is tagged limited private;

   --  Add a line, with its number or No_Number.
   procedure Add (S : in out Store; Text : String;
                  Number : Line_Number := No_Number);

   --  Split text on line ends, each line unnumbered.
   procedure Split (S : in out Store; Text : String);

   --  The same, taking a number out of columns First to Last of each record
   --  and out of its text: what a sequenced stream does, and what an
   --  ISPF-numbered member does, so it is written once.
   --
   --  A record too short for the field keeps all its text and gets
   --  No_Number: the last record of a file is often short, and that is not
   --  an error. A field that is neither digits nor blank raises
   --  Sources.Malformed, naming the line and From, because reading a wrong
   --  column range silently as data would be worse.
   procedure Split_Numbered
     (S     : in out Store;
      Text  : String;
      First : Positive;
      Last  : Positive;
      From  : String);

   function Count (S : Store) return Natural;

   --  Raises No_Such_Line, naming the count and the index, past the end.
   function Text (S : Store; Index : Positive) return String;
   function Number (S : Store; Index : Positive) return Line_Number;

   --  True once any line was added with a number of its own.
   function Any_Numbered (S : Store) return Boolean;

private

   type Line_Access is access String;

   type Line_Record is record
      Text   : Line_Access;
      Number : Line_Number := No_Number;
   end record;

   type Line_Array is array (Positive range <>) of Line_Record;
   type Line_Array_Access is access Line_Array;

   type Store is tagged limited record
      Lines    : Line_Array_Access;
      Used     : Natural := 0;
      Numbered : Boolean := False;
   end record;

end Sources.Line_Stores;
