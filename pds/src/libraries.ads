--  Libraries -- a simulated partitioned data set: one concrete kind of
--  Sources.Source (see sources.ads for the class and why it exists).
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
with Sources;

package Libraries is

   --  The name of the directory entry file inside a library. Upper case, no
   --  extension: it must be found alike on a caseless file system.
   Directory_Entry_Name : constant String := "PDSDIR";

   type Library (<>) is limited new Sources.Source with private;

   --  Raised when the path is not a directory, or cannot be read. A member
   --  that is not there raises Sources.Not_Found, and an entry file that
   --  cannot be understood Sources.Malformed, so that a caller holding a
   --  Source'Class need know only the class's exceptions.
   Not_A_Library : exception;

   --  Open a library. Members are the files in the directory, the entry file
   --  excepted; attributes come from the entry file where it names them, and
   --  from each member's own extended attribute where the entry file is
   --  silent. A library with no entry file is not an error: its members
   --  simply have no statistics yet.
   function Open (Path : String) return Library;

   --  The class's operations.
   overriding function Kind (L : Library) return String;
   overriding function Cannot_Represent (L : Library) return String;
   overriding function Member_Count (L : Library) return Natural;
   overriding function Member_Name (L : Library; Index : Positive)
      return String;
   overriding function Has_Member (L : Library; Name : String) return Boolean;
   overriding function Canonical_Name (L : Library; Name : String)
      return String;
   overriding function Attributes (L : Library; Name : String)
      return Members.Member_Attributes;
   overriding function Content (L : Library; Name : String) return String;

   --  A library's own: the path of a member's file, for the record I/O
   --  service to open, and the writing an archive cannot do.
   function Member_Path (L : Library; Name : String) return String;

   --  Set a member's attributes in the library's own copy of the directory.
   --  Nothing reaches the disk until Save.
   procedure Set_Attributes
     (L : in out Library; Name : String; A : Members.Member_Attributes);

   --  Rewrite the entry file whole, through a temporary file renamed over
   --  the old one: a directory half written is a library nobody can open.
   procedure Save (L : in out Library);

   --  True when Save has something to write.
   function Modified (L : Library) return Boolean;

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

   type Library (Path_Length : Natural) is
     limited new Sources.Source with record
      Path    : String (1 .. Path_Length);
      Entries : Member_Array_Access;
      Used    : Natural := 0;
      Dirty   : Boolean := False;
   end record;

end Libraries;
