--  Libraries.Filed -- a library held in one file, with a concrete subclass
--  per format.
--
--  WHAT THIS IS. The half of a library that is the same whatever the format
--  is: the file is opened and read once, the members found in it are kept,
--  and a subclass supplies only what its own format needs -- how to find
--  the members in the octets, and what the format cannot represent. A filed
--  library allocates nothing of its own: the room it takes is the file
--  system's business. Libraries.Tar is the first subclass.
--
--  WHY THE FORMATS SHARE THIS (Shmuel, 27 December 2026): "archives are
--  archives; who creates them is
--  irrelevant. This is a use case for subclassing", then "abstract class with
--  a concrete subclass for each archive type".
--
--  Every archive is a file holding a set of named members with their
--  attributes, so everything that does not depend on the format lives here:
--  the member table, the caseless lookup, and reading a member's octets from
--  the offset and length the table records. A subclass supplies three things
--  and no more --
--
--    Kind               "tar", "zip", "iebcopy", "xmit", "aws"
--    Cannot_Represent   what the format cannot hold, named plainly
--    Load               fill the member table from the file
--
--  and overrides Content only where the octets are not simply there, as a zip
--  member's are not.
--
--  Subclasses live in Libraries.Tar and its siblings. Adding a format adds a
--  child package and changes nothing else.
--
--  Written by Claude (Opus 5) for the zOS-clones project, 27 December 2026.

with Members;

package Libraries.Filed is

   type Base is abstract limited new Library with private;

   --  Open the archive file and fill the member table. Each subclass's own
   --  Open calls this after setting the file name.
   procedure Load (A : in out Base) is abstract;

   --  Settled here, for every format.
   --  A file holding a library -- a tar, a zip, an unload -- allocates
   --  nothing of its own: its room is the file system's business and not
   --  the library's, so there is no quota here to model.
   overriding function Space_Of (A : Base) return Libraries.Space is
     (Level => Libraries.Space_Level, Modelled => False, others => 0);

   overriding function Member_Count (A : Base) return Natural;
   overriding function Member_Name (A : Base; Index : Positive)
      return String;
   overriding function Has_Member (A : Base; Name : String) return Boolean;
   overriding function Canonical_Name (A : Base; Name : String)
      return String;
   overriding function Attributes (A : Base; Name : String)
      return Members.Member_Attributes;

   --  The octets a member occupies in the archive file. A format that stores
   --  its members as they are needs nothing more; one that packs them
   --  overrides this and uses Raw_Content to get at the stored octets.
   overriding function Content (A : Base; Name : String) return String;

   --  The file the library is held in.
   function Path (A : Base) return String;

   --  For the subclasses -- Libraries.Tar and its siblings, which are not
   --  children of this package, since a tar is a library and not a kind of
   --  "filed": name the file, add a member to the table, read stored octets,
   --  and find a member by name (0 when there is none).
   procedure Set_File (A : in out Base'Class; Path : String);

   procedure Add
     (A      : in out Base'Class;
      Name   : String;
      Offset : Natural;
      Length : Natural;
      Attr   : Members.Member_Attributes);

   function Raw_Content (A : Base'Class; Index : Positive) return String;

   function Find (A : Base'Class; Name : String) return Natural;

   --  How many members the table holds, for a subclass reporting on itself.
   function Entry_Count (A : Base'Class) return Natural;

private

   type Name_Access is access String;

   type Filed_Entry is record
      Name   : Name_Access;
      Offset : Natural := 0;   --  octets from the start of the file
      Length : Natural := 0;   --  octets of the member as stored
      Attr   : Members.Member_Attributes;
   end record;

   type Entry_Array is array (Positive range <>) of Filed_Entry;
   type Entry_Array_Access is access Entry_Array;

   type Base is abstract limited new Library with record
      File_Name : Name_Access;
      Entries   : Entry_Array_Access;
      Used      : Natural := 0;
   end record;

end Libraries.Filed;
