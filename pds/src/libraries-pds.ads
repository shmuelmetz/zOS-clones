--  Libraries -- a simulated partitioned data set: one concrete kind of
--  Libraries.PDS -- a library held as a directory: the working form of a
--  partitioned data set (framework.md 4.1), one member to a file, with the
--  statistics in an entry file beside them.
--
--  A library is a directory; a member is a file in it (framework.md 4.1).
--  What the file system does not keep -- the ISPF statistics, the record
--  format and length, the code page -- is kept in one text file in the
--  library, which this package reads and rewrites whole. A member's own
--  extended attribute is read as well, for the member carried in on its own;
--  the entry file wins where the two disagree.
--
--  Written by Claude (Opus 5) for the zOS-clones project, 27 December 2026,
--  from the specification in framework.md section 4.1. Specification by
--  Seymour J. Metz (Shmuel).

with Members;

package Libraries.PDS is

   --  The name of the directory entry file inside a library. Upper case, no
   --  extension: it must be found alike on a caseless file system.
   Directory_Entry_Name : constant String := "PDSDIR";

   type Handle (<>) is limited new Library with private;

   --  Raised when the path is not a directory, or cannot be read. A member
   --  that is not there raises Not_Found, and an entry file that
   --  cannot be understood Malformed, so that a caller holding a
   --  Source'Class need know only the class's exceptions.
   --  Open a library. Members are the files in the directory, the entry file
   --  excepted; attributes come from the entry file where it names them, and
   --  from each member's own extended attribute where the entry file is
   --  silent. A library with no entry file is not an error: its members
   --  simply have no statistics yet.
   function Open (Path : String) return Handle;

   --  What the LIBRARY carries, beside what each member carries (Shmuel,
   --  25 and 28 December 2026: "library carries default record length",
   --  "library: generations, statistics").
   --
   --  The default record length is the length a member has when its own
   --  entry records none: a library of FB 80 members states 80 once instead
   --  of eighty times. 0 means the library states none either, and then a
   --  member's length is simply not known -- it is not invented.
   function Default_Length (L : Handle) return Natural;
   procedure Set_Default_Length (L : in out Handle; Length : Natural);

   --  How many generations of a member the library keeps, the current one
   --  included: 1 keeps only the current one, 0 means nothing is recorded.
   --  Rotation on write is not written yet; what is here is the recording,
   --  so that a library carrying generations is not read as one that does
   --  not (pds/REQUIREMENTS.md).
   function Maximum_Generations (L : Handle) return Natural;
   procedure Set_Maximum_Generations (L : in out Handle; Kept : Natural);

   --  A member's length: its own where it records one, else the library's
   --  default, else 0. This is the answer a reader wants, and working it out
   --  here keeps every caller from repeating the rule.
   function Length_Of (L : Handle; Name : String) return Natural;

   --  The class's operations.
   overriding function Kind (L : Handle) return String;
   overriding function Cannot_Represent (L : Handle) return String;
   overriding function Member_Count (L : Handle) return Natural;
   overriding function Member_Name (L : Handle; Index : Positive)
      return String;
   overriding function Has_Member (L : Handle; Name : String) return Boolean;
   overriding function Canonical_Name (L : Handle; Name : String)
      return String;
   overriding function Attributes (L : Handle; Name : String)
      return Members.Member_Attributes;
   overriding function Content (L : Handle; Name : String) return String;

   --  A library's own: the path of a member's file, for the record I/O
   --  service to open, and the writing an archive cannot do.
   function Member_Path (L : Handle; Name : String) return String;

   --  Set a member's attributes in the library's own copy of the directory.
   --  Nothing reaches the disk until Save.
   procedure Set_Attributes
     (L : in out Handle; Name : String; A : Members.Member_Attributes);

   --  Rewrite the entry file whole, through a temporary file renamed over
   --  the old one: a directory half written is a library nobody can open.
   procedure Save (L : in out Handle);

   --  True when Save has something to write.
   function Modified (L : Handle) return Boolean;

private

   type Name_Access is access String;

   type Member_Record is record
      Name     : Name_Access;
      Attr     : Members.Member_Attributes;
      In_Entry : Boolean := False;   --  the entry file named it
      On_Disk  : Boolean := False;   --  a file of that name exists
   end record;

   type Member_Array is array (Positive range <>) of Member_Record;
   type Member_Array_Access is access Member_Array;

   type Handle (Path_Length : Natural) is
     limited new Library with record
      Path    : String (1 .. Path_Length);
      Entries : Member_Array_Access;
      Used    : Natural := 0;
      Dirty   : Boolean := False;
      --  What the library itself carries (see Default_Length above).
      Default_Len : Natural := 0;
      Max_Gens    : Natural := 0;
   end record;

end Libraries.PDS;
