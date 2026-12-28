--  Archives -- the abstract archive, with one concrete subclass per format.
--
--  Shmuel, 27 December 2026: "archives are archives; who creates them is
--  irrelevant. This is a use case for subclassing", then "abstract class with
--  a concrete subclass for each archive type".
--
--  Every archive is a file holding a set of named members with their
--  attributes, so everything that does not depend on the format lives here:
--  the member table, the caseless lookup, and reading a member's bytes from
--  the offset and length the table records. A subclass supplies three things
--  and no more --
--
--    Kind               "tar", "zip", "iebcopy", "xmit", "aws"
--    Cannot_Represent   what the format cannot hold, named plainly
--    Load               fill the member table from the file
--
--  and overrides Content only where the bytes are not simply there, as a zip
--  member's are not.
--
--  Subclasses live in Archives.Tar and its siblings. Adding a format adds a
--  child package and changes nothing else.
--
--  Written by Claude (Opus 5) for the zOS-clones project, 27 December 2026.

with Members;
with Sources;

package Archives is

   type Archive is abstract limited new Sources.Source with private;

   --  Open the archive file and fill the member table. Each subclass's own
   --  Open calls this after setting the file name.
   procedure Load (A : in out Archive) is abstract;

   --  Settled here, for every format.
   overriding function Member_Count (A : Archive) return Natural;
   overriding function Member_Name (A : Archive; Index : Positive)
      return String;
   overriding function Has_Member (A : Archive; Name : String) return Boolean;
   overriding function Canonical_Name (A : Archive; Name : String)
      return String;
   overriding function Attributes (A : Archive; Name : String)
      return Members.Member_Attributes;

   --  The bytes a member occupies in the archive file. A format that stores
   --  its members as they are needs nothing more; one that packs them
   --  overrides this and uses Raw_Content to get at the stored bytes.
   overriding function Content (A : Archive; Name : String) return String;

   --  The archive file itself.
   function Path (A : Archive) return String;

private

   type Name_Access is access String;

   type Archive_Entry is record
      Name   : Name_Access;
      Offset : Natural := 0;   --  bytes from the start of the file
      Length : Natural := 0;   --  bytes of the member as stored
      Attr   : Members.Member_Attributes;
   end record;

   type Entry_Array is array (Positive range <>) of Archive_Entry;
   type Entry_Array_Access is access Entry_Array;

   type Archive is abstract limited new Sources.Source with record
      File_Name : Name_Access;
      Entries   : Entry_Array_Access;
      Used      : Natural := 0;
   end record;

   --  For subclasses: add a member to the table, and read stored bytes.
   procedure Add
     (A      : in out Archive'Class;
      Name   : String;
      Offset : Natural;
      Length : Natural;
      Attr   : Members.Member_Attributes);

   function Raw_Content (A : Archive'Class; Index : Positive) return String;

   function Find (A : Archive'Class; Name : String) return Natural;

end Archives;
