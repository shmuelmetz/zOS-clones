--  Concatenations -- an ordered list of sources, and itself a source.
--
--  Shmuel, 27 December 2026: "does the class work on a library or on a
--  concatenation of libraries?" and "support concatenating different archive
--  types".
--
--  A concatenation is a search order, nothing more, so its parts may be of
--  any kind and need not agree about anything: a directory library, a tar, a
--  zip, an IEBCOPY unload, a single text file, or another concatenation. The
--  rules, from framework.md 4.1 --
--
--    * the first part holding a name wins, as on z/OS;
--    * a member's attributes come from the part it was found in, because they
--      describe the thing that was opened, not the first part of the list;
--    * mixing code pages is allowed: each member is read through the code
--      page service and delivered in the caller's page, and a byte with no
--      mapping is reported with the member, its holder and the offset;
--    * what the concatenation cannot represent is the union of what its parts
--      cannot, named part by part, so a caller writing to it can say what
--      will be lost.
--
--  Written by Claude (Opus 5) for the zOS-clones project, 27 December 2026.

with Members;
with Sources;

package Concatenations is

   type Chain is limited new Sources.Source with private;

   --  Build a concatenation by adding parts in search order. The chain does
   --  not own the parts: whoever opened them keeps them alive, which is also
   --  what lets one chain appear inside another.
   procedure Append (C : in out Chain; Part : Sources.Source_Access);

   function Part_Count (C : Chain) return Natural;

   --  Which part a member was found in, 0 when no part holds it. For
   --  diagnostics, and for a caller that must know where it is writing.
   function Part_Holding (C : Chain; Name : String) return Natural;

   function Part_Kind (C : Chain; Index : Positive) return String;

   overriding function Kind (C : Chain) return String;
   overriding function Cannot_Represent (C : Chain) return String;

   --  The members of every part, in search order, each name once: a name that
   --  appears in two parts is reported from the part that wins.
   overriding function Member_Count (C : Chain) return Natural;
   overriding function Member_Name (C : Chain; Index : Positive)
      return String;
   overriding function Has_Member (C : Chain; Name : String) return Boolean;
   overriding function Canonical_Name (C : Chain; Name : String)
      return String;
   overriding function Attributes (C : Chain; Name : String)
      return Members.Member_Attributes;
   overriding function Content (C : Chain; Name : String) return String;

   --  More parts than this in one concatenation is a mistake, not a use: the
   --  limit is high enough for anything a user means and low enough to catch
   --  a loop building a chain.
   Maximum_Parts : constant := 64;

   --  Raised when a part is added past the limit, or when a chain is added to
   --  itself, which would search for ever.
   Too_Many_Parts : exception;
   Circular       : exception;

private

   type Part_Array is array (1 .. Maximum_Parts) of Sources.Source_Access;

   type Chain is limited new Sources.Source with record
      Parts : Part_Array := [others => null];
      Used  : Natural    := 0;
   end record;

end Concatenations;
