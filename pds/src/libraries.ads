--  Libraries -- a simulated partitioned data set.
--
--  A library is a directory; a member is a file in it (framework.md 4.1).
--  What the file system does not keep -- the ISPF statistics, the record
--  format and length, the code page -- is kept in one text file in the
--  library, which this package reads and rewrites whole.
--
--  Written by Claude (Opus 5) for the zOS-clones project, 27 December 2026,
--  from the specification in framework.md section 4.1. Specification by
--  Seymour J. Metz (Shmuel).

with Ada.Calendar;

package Libraries is

   --  The name of the directory entry file inside a library. Upper case, no
   --  extension: it must be found alike on a caseless file system.
   Directory_Entry_Name : constant String := "PDSDIR";

   --  A field that is not known is not zero. A library may hold a member
   --  with no statistics at all -- a file copied in by the user -- and a
   --  statistic that no editor of ours can maintain stays unknown rather
   --  than being invented.
   type Count is new Natural;
   Unknown_Count : constant Count := Count'Last;

   type Statistics is record
      Version, Modification   : Count   := Unknown_Count;
      Created, Changed        : Ada.Calendar.Time;
      Has_Created             : Boolean := False;
      Has_Changed             : Boolean := False;
      Initial_Lines           : Count   := Unknown_Count;
      Current_Lines           : Count   := Unknown_Count;
      Modified_Lines          : Count   := Unknown_Count;
      Userid_Length           : Natural := 0;
      Userid                  : String (1 .. 8) := [others => ' '];
   end record;

   --  Where a member's code page came from. A member read in the
   --  installation default is marked as such, so that a later correction
   --  knows what it is correcting (framework.md 4.1).
   --  Where a member's code page came from. From_Attribute is the member's
   --  own extended attribute, read when the directory entry file says
   --  nothing: that is how a member carried in on its own keeps what it knew
   --  (framework.md 4.1).
   type Code_Page_Origin is
     (Unset, Recorded, From_Attribute, Default_Applied);

   type Record_Format is (Unspecified, Fixed, Variable, Undefined);

   type Member_Attributes is record
      Stats       : Statistics;
      Has_Stats   : Boolean          := False;
      Format      : Record_Format    := Unspecified;
      Length      : Natural          := 0;        --  0 = not stated
      Page_Origin : Code_Page_Origin := Unset;
      Page_Length : Natural          := 0;
      Page        : String (1 .. 16) := [others => ' '];
      --  The entry file and the member's own extended attribute name
      --  different code pages. The entry file wins, because it is the one a
      --  user can see and fix, and the disagreement is reported rather than
      --  resolved silently.
      Page_Disagrees    : Boolean          := False;
      Attribute_Length  : Natural          := 0;
      Attribute_Page    : String (1 .. 16) := [others => ' '];
   end record;

   type Library (<>) is limited private;

   --  A member known to the file system and to nothing else: every field
   --  not known rather than zero.
   function No_Attributes return Member_Attributes;

   --  Raised when a member is asked for and the library has no such file.
   Not_Found : exception;
   --  Raised when the directory entry file cannot be understood. The message
   --  names the file, the line number and what was wrong with it.
   Malformed : exception;
   --  Raised when the path is not a directory, or cannot be read.
   Not_A_Library : exception;

   --  Open a library. Members are the files in the directory, the entry file
   --  itself excepted; attributes come from the entry file where it names
   --  them. A library with no entry file is not an error: its members simply
   --  have no statistics yet.
   function Open (Path : String) return Library;

   --  Members, in the order the entry file gives them, then any file the
   --  entry file does not name, in the file system's order.
   function Member_Count (L : Library) return Natural;
   function Member_Name (L : Library; Index : Positive) return String;

   --  Names are matched caselessly, because the deployment target's file
   --  system is unknown and JFS and FAT32 fold case; the case the user gave
   --  is what Member_Name returns.
   function Has_Member (L : Library; Name : String) return Boolean;
   function Attributes (L : Library; Name : String) return Member_Attributes;

   --  Does the file system this library sits on carry extended attributes?
   --  Asked once, when the library is opened, because it is a property of the
   --  file system and not of the platform.
   function Attributes_Available (L : Library) return Boolean;

   --  The spelling the library holds for a member found caselessly: what the
   --  user gave when the member was created, which is what every report
   --  shows.
   function Canonical_Name (L : Library; Name : String) return String;

   --  The path of a member's file, for the record I/O service to open.
   function Member_Path (L : Library; Name : String) return String;

   --  Set a member's attributes in the library's own copy of the directory.
   --  Nothing reaches the disk until Save.
   procedure Set_Attributes
     (L : in out Library; Name : String; A : Member_Attributes);

   --  Rewrite the entry file whole, through a temporary file renamed over
   --  the old one: a directory half written is a library nobody can open.
   procedure Save (L : in out Library);

   --  True when Save has something to write.
   function Modified (L : Library) return Boolean;

private

   type Name_Access is access String;

   type Member_Record is record
      Name        : Name_Access;
      Attr        : Member_Attributes;
      In_Entry    : Boolean := False;   --  the entry file named it
      On_Disk     : Boolean := False;   --  a file of that name exists
   end record;

   type Member_Array is array (Positive range <>) of Member_Record;
   type Member_Array_Access is access Member_Array;

   type Library (Path_Length : Natural) is limited record
      Path           : String (1 .. Path_Length);
      Members        : Member_Array_Access;
      Used           : Natural := 0;
      Dirty          : Boolean := False;
      Has_Attributes : Boolean := False;
   end record;

end Libraries;
