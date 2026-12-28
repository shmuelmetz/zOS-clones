--  Sources.Opening -- open a member as whatever numbering it carries.
--
--  Shmuel, 28 December 2026: "part of the original simulated pds requirements
--  was support ispf and wylbur numbering." Recording the numbering in the
--  member's entry (members.ads) is half of it; honouring it when the member
--  is read is the other half, and this is where that happens, once, so that
--  no caller works out which kind to open and none of them disagree:
--
--    none    the member itself, read as records with no numbers
--    std     a sequenced stream over the member's octets, numbers in the
--            standard field -- the last eight columns of a fixed-length
--            record, the first eight of a variable-length one
--    cob     the same, numbers in columns 1 to 6
--    stdcob  the standard field, with the COBOL field left in the text:
--            ISPF keeps both, and which one a reader takes as THE number is
--            the caller's to say (Open_Cobol below)
--    wylbur  the WYLBUR kind, where the numbers were never in the text
--
--  The source is allocated, because which kind it is is known only here; the
--  caller holds a Source_Access and works over the class.
--
--  Written by Claude (Opus 5) for the zOS-clones project, 28 December 2026.

with Libraries;
with Concatenations;

package Sources.Opening is

   --  A member of a concatenation, read as the numbering it carries. Raises
   --  Libraries.Not_Found, naming the member, when no part holds it, and
   --  Numbering.Unknown_Placement when the member says STD numbering but its
   --  record format is not recorded -- the standard field's columns depend
   --  on it, and guessing would put the number over the data.
   function Open
     (From : not null Concatenations.Chain_Access; Name : String)
      return Source_Access;

   --  The same for one library, without a concatenation around it.
   function Open
     (From : not null Libraries.Library_Access; Name : String)
      return Source_Access;

   --  For a member with both ISPF fields: the COBOL field as the number
   --  instead of the standard one. Raises Constraint_Error for a member
   --  whose numbering is not stdcob, since there is no second field to
   --  choose.
   function Open_Cobol
     (From : not null Libraries.Library_Access; Name : String)
      return Source_Access;

end Sources.Opening;
