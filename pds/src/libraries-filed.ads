--  Libraries.Filed -- a partitioned data set that arrives as one file: a
--  tar, a zip, an IEBCOPY unload, an XMIT, a tape image.
--
--  WHAT THIS IS, CONCRETELY. Give a subclass of this the path of one file
--  and it presents what is inside that file as members. MYLIB.tar holding
--  PARSER and SCANNER answers two member names, and a caller reads PARSER's
--  octets without unpacking anything to disk. The members are not files of
--  the file system here, as they are in Libraries.PDS: they are stretches
--  of octets inside the one file, found by reading its own table of
--  contents.
--
--  WHAT THIS PACKAGE DOES AND WHAT A SUBCLASS DOES. This package does what
--  every format needs alike: open the file, read it once, keep what was
--  found, answer the member names and hand back a member's octets and
--  attributes. A subclass supplies only what is particular to its format --
--  where the members are in the octets, and what the format cannot
--  represent, such as tar's silence about record format. Libraries.Tar is
--  the first.
--
--  No space is modelled: the room the one file takes is the file system's
--  business, not a data set's allocation, so a filed library answers "not
--  modelled" when asked what space it accounts for.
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

   --  Statistics, settled here for every format that has nowhere to put
   --  them, which is the common case among archives: tar as it is written by
   --  tar, 7z, ar, a compressed stream. A format with room of its own --
   --  an IEBCOPY unload's directory entries, a pax header, a zip extra
   --  field -- overrides these three (libraries.ads, and pds/FORMATS.md for
   --  the mapping each defines).
   overriding function Statistics_Held (A : Base) return Statistics_Support
     is (None);
   overriding function Statistics_Of_Format (A : Base)
      return Statistics_Fidelity is (All_Absent);
   overriding function Statistics_Mapping (A : Base) return String is ("");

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

   --  WRITING IS A PROPERTY OF THE FORMAT, AND THE FORMATS DIFFER (Shmuel,
   --  28 December 2026: "zip supports adding/replacing members, at the
   --  expense of space"). A zip takes a new member by appending its local
   --  header and data and rewriting the central directory, and replaces one
   --  the same way, the directory pointing at the new copy while the old
   --  copy's octets stay in the file as dead space. A tar appends likewise.
   --  That cost is exactly the waste a PDS accounts for, and the remedy is
   --  the same: rewrite the archive without the dead entries, which is what
   --  a compress is.
   --
   --  So False here is a DEFAULT for a format whose writing is not written
   --  yet -- which is all of them at present, since every archive this
   --  project has met so far arrived as somebody else's file -- and not a
   --  claim that archives cannot be written. A format overrides these four
   --  as it gains the ability, and nothing else changes: a caller with a
   --  Library_Access writes to it by the same calls it uses on a PDS
   --  (libraries.ads, "Writing"). Until then the refusal names the format
   --  and says it is this program that cannot yet, not the format.
   overriding function Writable (A : Base) return Boolean is (False);

   overriding procedure Add_Member
     (A       : in out Base;
      Name    : String;
      Content : String;
      Attr    : Members.Member_Attributes);

   overriding procedure Replace_Member
     (A       : in out Base;
      Name    : String;
      Content : String;
      Attr    : Members.Member_Attributes);

   overriding procedure Delete_Member (A : in out Base; Name : String);

   --  Nothing is held apart from the members, and nothing was written.
   overriding procedure Save (A : in out Base) is null;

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
