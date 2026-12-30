--  Sources.Streamed -- what the three stream kinds share.
--
--  Shmuel's four kinds of source (sources.ads) include three streams:
--  unsequenced, sequenced and WYLBUR. All three are one file, read whole,
--  with whatever its extended attribute says about its code page; they
--  differ only in how the octets divide into lines and where the numbers
--  come from. That difference is the whole of each kind, so everything else
--  is here.
--
--  This is an implementation class, not a level of the taxonomy: a sequenced
--  stream is a kind of source, not a kind of "streamed". Its concrete kinds
--  are siblings, named as Shmuel named them -- Sources.Unsequenced,
--  Sources.Sequenced, Sources.Wylbur -- so what a kind needs from here is
--  public and documented as such, as in Libraries.Filed.
--
--  Written by Claude (Opus 5) for the zOS-clones project, 27 December 2026.

with Members;
with Sources.Line_Stores;

package Sources.Streamed is

   type Base is abstract limited new Source with private;

   --  Divide the octets into lines, and take the numbers where the kind has
   --  them. Each kind's own Open calls this after the file is read.
   procedure Parse (S : in out Base) is abstract;

   --  Settled here, for every stream kind.
   overriding function Name (S : Base) return String;
   overriding function Attributes (S : Base) return Members.Member_Attributes;
   overriding function Content (S : Base) return String;
   overriding function Line_Count (S : Base) return Natural;
   overriding function Line_Text (S : Base; Index : Positive) return String;
   overriding function Modification_Level_Of (S : Base; Index : Positive)
      return Modification_Level;
   overriding function Sequence_Number_Of (S : Base; Index : Positive)
      return Line_Number;

   --  Where it was read from: the file's path, or "member X of a pds" for a
   --  stream read over a member's octets. It appears in the diagnostics, so
   --  it says which of the two it was.
   function Path (S : Base) return String;

   --  For the kinds: read the file and its attribute, then parse. Raises
   --  Not_A_Stream, naming the path and what it is instead, when the path is
   --  not an ordinary file.
   procedure Read_File (S : in out Base'Class; Path : String);

   --  For the kinds: the same over a member's octets instead of a file.
   --  Shmuel's taxonomy puts the four kinds of source side by side, so a
   --  member stored in WYLBUR edit format, or with a sequence field, reaches
   --  a program as that stream kind read over the member's octets -- the
   --  numbering is the stream kind's, and the member is where the octets came
   --  from. The attributes are the library's, so a member's code page is not
   --  lost by reading it this way.
   procedure Read_Member
     (S     : in out Base'Class;
      Name  : String;
      Octets : String;
      Attr  : Members.Member_Attributes;
      From  : String);

   --  For the kinds, while parsing: the octets as read, and the two ways to
   --  put lines in -- one at a time, with its number, or by splitting text
   --  on line ends with no numbers.
   function Octets (S : Base'Class) return String;

   procedure Add_Line (S : in out Base'Class; Text : String;
                       Number : Line_Number := No_Number);

   procedure Split_Lines (S : in out Base'Class; Text : String);

   --  The same, taking a number out of columns First to Last of each record
   --  and out of its text: a sequenced stream's work, shared with an
   --  ISPF-numbered member (sources-line_stores.ads).
   --  Level_Last ends the field where its last two columns hold the line's
   --  modification level; 0 where the field is the number alone
   --  (sources-line_stores.ads).
   procedure Split_Numbered
     (S          : in out Base'Class;
      Text       : String;
      First      : Positive;
      Last       : Positive;
      From       : String;
      Level_Last : Natural := 0);

   --  Raised when the path is not an ordinary file.
   Not_A_Stream : exception;

private

   type Octet_Access is access String;
   type Name_Access is access String;

   type Base is abstract limited new Source with record
      File_Path : Name_Access;
      Base_Name : Name_Access;
      Data      : Octet_Access;
      Attr      : Members.Member_Attributes;
      Store     : Line_Stores.Store;
   end record;

end Sources.Streamed;
