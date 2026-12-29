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
--  So a concatenation is NOT a library, and this package does not pretend
--  that it is. A library (libraries.ads) holds named members: the simulated
--  PDS, a tar, a zip, an IEBCOPY unload. A concatenation holds libraries, in
--  search order, and its work is to say WHICH OF THEM ANSWERS to a name. A
--  library on its own is a library, not a concatenation of one part; a
--  program that wants one library asks that library.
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

   --  Each part's own space, in octets. A chain has no space of its own to
   --  report: the parts allocate separately, in units of their own, and a
   --  total over them would be a number no file system would honour.
   function Part_Space (C : Chain; Index : Positive) return Libraries.Space;

   --  The members of every part, in search order, each name once: a name in
   --  two parts is reported from the part that wins.
   function Member_Count (C : Chain) return Natural;
   function Member_Name (C : Chain; Index : Positive) return String;
   function Has_Member (C : Chain; Name : String) return Boolean;
   function Canonical_Name (C : Chain; Name : String) return String;
   function Attributes (C : Chain; Name : String)
      return Members.Member_Attributes;
   function Content (C : Chain; Name : String) return String;

   --  The union of what the parts cannot represent, named part by part.
   function Cannot_Represent (C : Chain) return String;

   ------------------------------------------------------------------
   --  What is behind the winner, and where a write goes
   ------------------------------------------------------------------

   --  The next part after After that answers to a name, 0 when there is
   --  none. The first part holding a name wins, so every copy this reports
   --  is one the chain cannot reach: a caller that lists members would
   --  otherwise hide the fact that there are others.
   function Next_Part_Holding (C : Chain; Name : String; After : Natural)
      return Natural;

   --  How many parts hold a name at all, the winner included.
   function Parts_Holding (C : Chain; Name : String) return Natural;

   --  The library a part denotes, descending through a part that is itself
   --  a chain, so that the answer is always a library. Raises
   --  Libraries.Not_Found where there is no such part.
   function Library_Of_Part (C : Chain; Index : Positive)
      return Libraries.Library_Access;

   ------------------------------------------------------------------
   --  Writing: the first part takes it
   ------------------------------------------------------------------
   --
   --  WHY WRITING IS HERE (Shmuel, 28 December 2026: "The abstract container
   --  class supports write", correcting an argument of mine that rested on
   --  its not doing so). A library is written through libraries.ads, so a
   --  chain can direct a write at a part without knowing the part's format,
   --  exactly as it directs a read at the part that answers. Writing through
   --  a concatenation is not a caller's invention either: it is what the
   --  original does. A DD whose concatenated data sets are opened for output
   --  writes to the FIRST of them, and an ISPF edit of a member found
   --  further down the list saves to the first library. So:
   --
   --    * a write goes to the first part, whatever part a read of that name
   --      would find;
   --    * it is refused, naming the format, where that part cannot take a
   --      write -- which is a property of the format, not of the chain;
   --    * a member written into the first part HIDES any of that name
   --      further down, and Shadows_On_Write says so before the write, so a
   --      caller can tell the user what it is about to make unreachable.
   --
   --  A caller that means some other part writes to that part itself, by
   --  Library_Of_Part: the chain presses nothing on it.
   function Writable (C : Chain) return Boolean;

   procedure Add_Member
     (C       : in out Chain;
      Name    : String;
      Content : String;
      A       : Members.Member_Attributes);

   procedure Replace_Member
     (C       : in out Chain;
      Name    : String;
      Content : String;
      A       : Members.Member_Attributes);

   --  Deleting takes the name out of the FIRST part, as a write does, and is
   --  refused where the first part does not hold it: the copy a read would
   --  find may be further down, and deleting a name one has not got is a
   --  mistake worth hearing about rather than a silent reach into part 3.
   procedure Delete_Member (C : in out Chain; Name : String);

   --  Make the writes permanent in the part they went to.
   procedure Save (C : in out Chain);

   --  Which part a write would go to (1, or 0 for a chain with no parts),
   --  and what writing a name there would hide: the first part after it that
   --  holds the name, 0 when none does.
   function Part_Written_To (C : Chain) return Natural;
   function Shadows_On_Write (C : Chain; Name : String) return Natural;

   --  What the library holding a member keeps of its statistics, and how it
   --  says so. By NAME, not by chain: a member's statistics come from the
   --  part it was found in, as its attributes and its code page do, and a
   --  chain of a PDS and a tar has no single answer. Raises
   --  Libraries.Not_Found where no part holds the name.
   function Statistics_Held (C : Chain; Name : String)
      return Libraries.Statistics_Support;
   function Statistics_Mapping (C : Chain; Name : String) return String;

   --  More parts than this in one concatenation is a mistake, not a use.
   Maximum_Parts : constant := 64;

   --  Raised when a part is added past the limit, or when the part added is
   --  a chain from which this chain can be reached -- itself, or a chain
   --  that holds it however deep -- which would search for ever.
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
