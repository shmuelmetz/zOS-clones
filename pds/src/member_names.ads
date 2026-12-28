--  Member_Names -- what a member may be called.
--
--  WHAT THIS IS. The one place that decides whether a string is a member
--  name, and the one place that refuses one, so that every holder of
--  members refuses alike and says the same thing when it does.
--
--  WHAT A NAME MAY HOLD (Shmuel, 25 December 2026): "Member names may use
--  any Unicode alphanumeric,
--  #, $, @, _".
--
--  So this is wider than a z/OS member name, which is eight octets of upper
--  case A-Z, 0-9, #, $, @ with a letter or one of those three first. The
--  reasons for taking the wider rule are his to give; the ones that follow
--  from it are these:
--
--    * a name is Unicode, held here as UTF-8, because the platforms of
--      framework.md 5.1 name files in Unicode and a member of a simulated PDS
--      is a file in the working form;
--    * "alphanumeric" is Unicode's own letter-or-digit, so a Hebrew or Greek
--      letter is a letter: deciding otherwise would be inventing a rule he did
--      not state;
--    * the three mainframe characters and the underscore are allowed
--      anywhere, including first, since nothing he wrote says otherwise;
--    * no length limit is imposed here. A length limit belongs to the format
--      a member is written to -- eight octets in an IEBCOPY unload, as many as
--      the file system allows in the working form -- and that is the writing
--      library's to enforce and report, not this package's to assume.
--
--  What is NOT allowed is anything else: a space, a dot, a slash, a comma, a
--  control character. A dot matters most, because the working form keeps a
--  member in a file of the same name and the entry file is PDSDIR: a name
--  with a path separator or a dot in it could name something other than the
--  member meant.
--
--  Written by Claude (Opus 5) for the zOS-clones project, 28 December 2026.

package Member_Names is

   --  Is this a member name? The name is UTF-8; an ill-formed sequence is
   --  not a name.
   function Is_Valid (Name : String) return Boolean;

   --  Why it is not, for a message: the character and where it is, or what is
   --  wrong with the encoding. "" when it is valid.
   function Why_Invalid (Name : String) return String;

   --  Raise Bad_Name, with Why_Invalid's text and the name, unless it is
   --  valid. Every library calls this before it writes a name down.
   procedure Check (Name : String);

   --  Raised by Check. Text: the name and what is wrong with it.
   Bad_Name : exception;

end Member_Names;
