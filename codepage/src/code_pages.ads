--  code_pages.ads -- the shared code page service (framework.md section 2
--  and section 4.1). One service for every project: a table is loaded once,
--  by name, and conversion goes through it.
--
--  Written with LLM assistance from Claude (Opus 5) for Seymour J. Metz
--  (Shmuel), 27 December 2026. License: MIT, with the repository.
--
--  Two rules shape this interface.
--
--  * Never guess silently. There is no default code page and no fallback: a
--    table that is not there is an error naming the page and the file it was
--    looked for in.
--  * An unchanged file is written back octet for octet, including octets the
--    code page does not define. So a octet with no code point is carried as
--    itself, and Is_Undefined says so rather than substituting anything.

with Interfaces;

package Code_Pages is

   --  The architectural level of the table format, which every table states
   --  in its first line: "zosclones-codepage-table 1". It is part of the
   --  structure, not a comment on it, so a reader meeting a level it does
   --  not know refuses the file instead of reading its lines by guesswork
   --  (Shmuel, 28 December 2026).
   Table_Level : constant := 1;

   type Octet is new Interfaces.Unsigned_8;
   type Code_Point is new Interfaces.Unsigned_32;

   --  A code point no character has, used where a octet is undefined. It is
   --  not U+FFFD: a replacement character would be a substitution, and this
   --  package substitutes nothing.
   No_Code_Point : constant Code_Point := 16#FFFF_FFFF#;

   --  Unconstrained: a page carries its own name, so the discriminant is
   --  set when it is loaded.
   type Page (<>) is limited private;
   type Page_Access is access all Page;

   Not_Found      : exception;  --  no table for that name
   Malformed      : exception;  --  the table file does not parse
   Not_Represented : exception; --  the code point has no octet in that page

   --  Load the table named "037", "8859-15" and so on from Table_Directory.
   --  Raises Not_Found or Malformed, each naming the page and the file.
   function Load (Name : String; Table_Directory : String) return Page_Access;

   function Name (Of_Page : Page) return String;

   --  Octet to code point. Returns No_Code_Point where the page leaves the
   --  octet undefined; the caller keeps the octet.
   function To_Code_Point (Of_Page : Page; B : Octet) return Code_Point;

   function Is_Undefined (Of_Page : Page; B : Octet) return Boolean;

   --  Code point to octet. Raises Not_Represented, naming the code point and
   --  the page, rather than substituting a character.
   function To_Octet (Of_Page : Page; C : Code_Point) return Octet;

   function Is_Represented (Of_Page : Page; C : Code_Point) return Boolean;

private

   type Map_To_Code_Point is array (Octet) of Code_Point;

   --  The reverse map is built when the table is loaded. Only the Basic
   --  Multilingual Plane is mapped backwards: no single-octet page carries a
   --  character above it, and a code point outside the range is reported as
   --  not represented rather than looked up.
   type Reverse_Entry is record
      B       : Octet    := 0;
      Present : Boolean := False;
   end record;

   type Map_To_Octet is array (Code_Point range 0 .. 16#FFFF#) of Reverse_Entry;

   type Page (Name_Length : Natural) is limited record
      Page_Name   : String (1 .. Name_Length);
      Forward     : Map_To_Code_Point;
      Reverse_Map : Map_To_Octet;
   end record;

end Code_Pages;
