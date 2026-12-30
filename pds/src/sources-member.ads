--  Sources.Member -- a member of a concatenation: the first of the four
--  kinds of source (sources.ads).
--
--  The chain says which part answers to the name; the member is then held by
--  that library, so reading and writing go where it actually lives and its
--  attributes are the ones that library keeps. A concatenation of one part is
--  how one library is read, which is what a DD naming one data set is.
--
--  Lines come from splitting the member's octets on line ends, which is right
--  for the working form of framework.md 4.1 (a directory, one member to a
--  file) and for a tar. A member stored with a record format of its own, or
--  in WYLBUR edit format, is the record I/O service's business, and that
--  service is not written yet: until it is, Numbered is False here.
--
--  Written by Claude (Opus 5) for the zOS-clones project, 27 December 2026.

with Members;
with Libraries;
with Concatenations;
with Sources.Line_Stores;

package Sources.Member is

   type Handle (<>) is limited new Source with private;

   --  Pick a member out of a concatenation. Raises Libraries.Not_Found,
   --  naming the member, when no part of the chain holds it. The chain must
   --  outlive the handle: a concatenation is built once and read many times.
   function Open
     (From : not null Concatenations.Chain_Access; Name : String)
      return Handle;

   overriding function Kind (S : Handle) return String;
   overriding function Name (S : Handle) return String;
   overriding function Cannot_Represent (S : Handle) return String;
   overriding function Attributes (S : Handle) return Members.Member_Attributes;
   overriding function Content (S : Handle) return String;
   overriding function Line_Count (S : Handle) return Natural;
   overriding function Line_Text (S : Handle; Index : Positive) return String;
   overriding function Fractional_Numbers (S : Handle) return Boolean;
   overriding function Has_Sequence_Numbers (S : Handle) return Boolean;
   overriding function Modification_Level_Of (S : Handle; Index : Positive)
      return Modification_Level;
   overriding function Sequence_Number_Of (S : Handle; Index : Positive)
      return Line_Number;

   --  Which part of the concatenation it was found in, and the library that
   --  holds it -- for a caller that needs what only one kind of library
   --  offers, such as a PDS member's path.
   function Part_Number (S : Handle) return Positive;
   function Held_By (S : Handle) return Libraries.Library_Access;

private

   type Handle (Name_Length : Natural) is limited new Source with record
      Member_Name : String (1 .. Name_Length);
      Held        : Libraries.Library_Access;
      Part        : Positive := 1;
      Attr        : Members.Member_Attributes;
      Lines       : Line_Stores.Store;
   end record;

end Sources.Member;
