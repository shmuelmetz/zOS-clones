--  Text_Files -- a plain file as a source of members, holding exactly one.
--
--  Shmuel, 27 December 2026: "don't forget that a source can be a text file,
--  with or without EA." A sequential data set is as much a source as a
--  library or an archive: one member, named by the file, with whatever the
--  file itself knows about it.
--
--  What it knows is what its extended attribute says, where the file system
--  carries one -- the code page a member kept when it was carried in on its
--  own -- and nothing more. No statistics, because nothing holds them: the
--  fields read unknown, not zero.
--
--  Written by Claude (Opus 5) for the zOS-clones project, 27 December 2026.

with Members;
with Sources;

package Text_Files is

   type Handle (<>) is limited new Sources.Source with private;

   --  Open a file as a source. The member's name is the file's own simple
   --  name, and its code page comes from the file's extended attribute where
   --  there is one.
   function Open (Path : String) return Handle;

   --  Raised when the path is not an ordinary file.
   Not_A_File : exception;

   overriding function Kind (F : Handle) return String;
   overriding function Cannot_Represent (F : Handle) return String;
   overriding function Member_Count (F : Handle) return Natural;
   overriding function Member_Name (F : Handle; Index : Positive)
      return String;
   overriding function Has_Member (F : Handle; Name : String) return Boolean;
   overriding function Canonical_Name (F : Handle; Name : String)
      return String;
   overriding function Attributes (F : Handle; Name : String)
      return Members.Member_Attributes;
   overriding function Content (F : Handle; Name : String) return String;

   function Path (F : Handle) return String;

private

   type Handle (Path_Length, Name_Length : Natural) is
     limited new Sources.Source with record
      File_Path : String (1 .. Path_Length);
      Name      : String (1 .. Name_Length);
      Attr      : Members.Member_Attributes;
   end record;

end Text_Files;
