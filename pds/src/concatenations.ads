--  Concatenations -- an ordered list of containers, searched in turn.
--
--  WHAT THIS IS. What a DD statement naming several data sets is on the
--  original: a list of libraries read as one, the first part holding a name
--  winning. A chain reports its parts, what the parts cannot represent, and
--  each part's own space; it holds no members of its own and allocates
--  nothing of its own.
--
--  WHY IT TAKES PARTS OF ANY KIND (Shmuel, 27 December 2026): "support
--  concatenating different archive types",
--  then "don't conflate container with concatenation".
--
--  So a concatenation is NOT a container, and this package no longer pretends
--  that it is. A container (containers.ads) holds named members: a library, a
--  tar, a zip, a text file. A concatenation holds containers, in search
--  order, and its work is to say which of them answers to a name. A library
--  on its own is a container, not a concatenation of one part; a program that
--  wants one container asks that container.
--
--  A part may itself be a concatenation, which is how a DD built from other
--  DDs behaves: the two sorts of part are distinct, and resolving a name
--  descends through them.
--
--  The rules, from framework.md 4.1:
--
--    * the first part holding a name wins, as on z/OS;
--    * a member's attributes come from the part it was found in, because they
--      describe the thing that was opened, not the first part of the list;
--    * mixing code pages is allowed: each member is read through the code
--      page service and delivered in the caller's page;
--    * what the concatenation cannot represent is the union of what its parts
--      cannot, named part by part.
--
--  Written by Claude (Opus 5) for the zOS-clones project, 27 December 2026.

with Members;
with Libraries;

package Concatenations is

   type Chain is limited private;

   --  A chain is reached by access where something must refer to it and it
   --  must outlive that reference: a nested part, or a source.
   type Chain_Access is access all Chain;

   --  Parts are added in search order. The chain does not own its parts:
   --  whoever opened them keeps them alive.
   procedure Append (C : in out Chain; Part : Libraries.Library_Access);
   procedure Append (C : in out Chain; Part : Chain_Access);

   function Part_Count (C : Chain) return Natural;

   --  What a part is: a library of some kind, or another concatenation.
   type Part_Sort is (A_Library, A_Concatenation);
   function Sort_Of_Part (C : Chain; Index : Positive) return Part_Sort;

   --  The kind of a part, for a diagnostic: a library's own kind
   --  ("library", "tar", "file"), or "concatenation".
   function Part_Kind (C : Chain; Index : Positive) return String;

   --  Which part of THIS chain answers to a name, 0 when none does. A part
   --  that is itself a chain answers when any of its own parts does.
   function Part_Holding (C : Chain; Name : String) return Natural;

   --  The container that actually holds the member, descending through
   --  nested concatenations. Raises Libraries.Not_Found when none does.
   function Holding_Library (C : Chain; Name : String)
      return Libraries.Library_Access;

   --  The members of every part, in search order, each name once: a name in
   --  two parts is reported from the part that wins.
   --  Each part's own space, in octets. A chain has no space of its own to
   --  report: the parts allocate separately, in units of their own, and a
   --  total over them would be a number no file system would honour.
   function Part_Space (C : Chain; Index : Positive) return Libraries.Space;

   function Member_Count (C : Chain) return Natural;
   function Member_Name (C : Chain; Index : Positive) return String;
   function Has_Member (C : Chain; Name : String) return Boolean;
   function Canonical_Name (C : Chain; Name : String) return String;
   function Attributes (C : Chain; Name : String)
      return Members.Member_Attributes;
   function Content (C : Chain; Name : String) return String;

   --  The union of what the parts cannot represent, named part by part.
   function Cannot_Represent (C : Chain) return String;

   --  More parts than this in one concatenation is a mistake, not a use.
   Maximum_Parts : constant := 64;

   --  Raised when a part is added past the limit, or when a chain is added
   --  to itself, which would search for ever.
   Too_Many_Parts : exception;
   Circular       : exception;

private

   type Part (Sort : Part_Sort := A_Library) is record
      case Sort is
         when A_Library =>
            Held : Libraries.Library_Access;
         when A_Concatenation =>
            Nested : Chain_Access;
      end case;
   end record;

   type Part_Array is array (1 .. Maximum_Parts) of Part;

   type Chain is limited record
      Parts : Part_Array;
      Used  : Natural := 0;
   end record;

end Concatenations;
