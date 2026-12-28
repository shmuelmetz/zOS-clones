--  attrset -- write one extended attribute on one file, and say whether it
--  got through. A test aid, built with the library it tests.
--
--  Why it exists: a test of "a member carried in on its own keeps the code
--  page it knew" has to put an attribute on a file before the library reads
--  it, and it must do so the way the file system in front of it keeps one.
--  The test harness is ooRexx, which has no call for extended attributes, so
--  the fixture first wrote an NTFS alternate data stream by file name -- which
--  on a POSIX system silently creates an ordinary file with a colon in its
--  name -- and then called setfattr, which made the suite need the attr
--  package installed on every system anybody ports to. Neither is right: the
--  project already owns this operating-system layer, in File_Attributes, with
--  one body per platform. This exposes it, so the fixture needs nothing
--  installed and exercises the same call the library does (Shmuel, 28
--  December 2026, on the attr install: "WTF?").
--
--  It reports a file system that cannot hold attributes as a refusal, so the
--  tests that need one are skipped with a message rather than failed.
--
--      attrset <file> <name> <value>
--
--  Written by Claude (Opus 5) for the zOS-clones project, 28 December 2026.

with Ada.Command_Line; use Ada.Command_Line;
with Ada.Text_IO;      use Ada.Text_IO;
with File_Attributes;
with Diagnostics;

procedure Attrset is
   Written : Boolean;
begin
   if Argument_Count /= 3 then
      Put_Line (Standard_Error, "usage: attrset <file> <name> <value>");
      Set_Exit_Status (Failure);
      return;
   end if;

   File_Attributes.Write
     (Path    => Argument (1),
      Name    => Argument (2),
      Value   => Argument (3),
      Written => Written);

   if not Written then
      Put_Line (Standard_Error,
                "the file system holding " & Argument (1) &
                " does not carry extended attributes");
      Set_Exit_Status (Failure);
      return;
   end if;

   --  Read it back, so a success here means the attribute is really there.
   if File_Attributes.Read (Argument (1), Argument (2)) /= Argument (3) then
      Put_Line (Standard_Error,
                "the attribute " & Argument (2) & " on " & Argument (1) &
                " did not read back as it was written");
      Set_Exit_Status (Failure);
      return;
   end if;
exception
   when File_Attributes.Attribute_Error =>
      Put_Line (Standard_Error, Diagnostics.Whole_Text_Of_Last_Diagnostic);
      Set_Exit_Status (Failure);
end Attrset;
