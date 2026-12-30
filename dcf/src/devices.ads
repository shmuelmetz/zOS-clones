--  devices.ads -- reading a device description, and holding it to
--  dcf/device-description.md (sections 2.1, 2.2 and 4).
--
--  Written with LLM assistance from Claude (Opus 5) for Seymour J. Metz
--  (Shmuel), 29 December 2026. License: MIT, with the repository.
--
--  WHAT IT IS FOR. A description is data, not code: a .dev file of
--  "name = value" lines, resolved through a search path, with "like" naming
--  the description it starts from. This package reads one, says where every
--  field came from, and refuses what section 4 refuses. The formatter asks it
--  for geometry; the renderer may refuse a device it cannot serve, which is
--  the renderer's business and not this package's.
--
--  REFUSALS ARE A LIST, NOT AN EXCEPTION. A description wrong in six ways is
--  reported once, because a user retyping a file wants every mistake at once.
--  Load raises Device_Error only when asked to, with every refusal in its
--  message, for the caller that wants a device or nothing.
--
--  NOTHING IS DEFAULTED. A field this package was not given is a field the
--  description did not state, and a required one missing is a refusal naming
--  the field, the class and the chain searched. That follows the code page
--  service: no default page, no substitution.

private with Ada.Containers.Indefinite_Ordered_Maps;
private with Ada.Containers.Indefinite_Vectors;
with Ada.Strings.Unbounded; use Ada.Strings.Unbounded;

package Devices is

   Device_Error : exception;

   --  How deep a chain of "like" may go, as the imbed nesting is bounded.
   Max_Like_Depth : constant := 8;

   --  The search path: the directories a name is looked for in, in order, as
   --  the Devices library chain of script-command.md section 2.
   type Search_Path is array (Positive range <>) of Unbounded_String;

   function Dir (Name : String) return Unbounded_String
     renames To_Unbounded_String;

   type Description is limited private;

   --  Read Name.dev, and everything it is like, from the first directory of
   --  Path holding each. Nothing is raised: what went wrong is in Refusals.
   --
   --  As_Base says the description is being read as something another is
   --  like, not as a device. A base is partial on purpose -- base-line states
   --  no nl, so it states neither bs nor carriage-control, and a base that
   --  guessed would hand a printer a bs the specification refuses -- so
   --  completeness is asked of a description used as a device and not of one
   --  used as a base. Everything else is asked of both.
   procedure Read
     (Into    : out Description;
      Name    : String;
      Path    : Search_Path;
      As_Base : Boolean := False);

   function Refusal_Count (Of_Description : Description) return Natural;
   function Refusal (Of_Description : Description; N : Positive) return String;

   --  A name held by more than one part of the chain is shadowed and said to
   --  be (script-command.md section 2): the part used wins, and the others
   --  are reported here. Shadowing is not a refusal -- putting a site's own
   --  1403 in front of ours is what a chain is for -- but it is never
   --  silent, because a description a shop thinks it is using and is not is
   --  a day lost to the wrong page length.
   function Shadowing_Count (Of_Description : Description) return Natural;
   function Shadowing (Of_Description : Description; N : Positive) return String;

   --  The value of a field, "" where the description does not state it, and
   --  the file that stated it, which is what --show-device prints.
   function Value  (Of_Description : Description; Field : String) return String;
   function Origin (Of_Description : Description; Field : String) return String;

   function Field_Count (Of_Description : Description) return Natural;
   function Field_Name  (Of_Description : Description; N : Positive) return String;

   --  The chain, the description first and its ultimate base last.
   function Chain (Of_Description : Description) return String;

   --  Read, and raise Device_Error where there is a refusal: the formatter
   --  asks for a device and must not be handed a half-read one (framework.md
   --  section 8, rule 0e). It is raised through the diagnostics service, so
   --  a handler prints Diagnostics.Text_Of (E) to see every refusal; the
   --  exception message itself holds only as much as an exception message
   --  holds, which is 200 characters and less than one refusal often needs.
   procedure Load
     (Into : out Description;
      Name : String;
      Path : Search_Path);

private

   package Field_Maps is new Ada.Containers.Indefinite_Ordered_Maps
     (Key_Type => String, Element_Type => String);

   package String_Vectors is new Ada.Containers.Indefinite_Vectors
     (Index_Type => Positive, Element_Type => String);

   type Description is limited record
      Fields   : Field_Maps.Map;
      Origins  : Field_Maps.Map;
      Order    : String_Vectors.Vector;
      Refusals  : String_Vectors.Vector;
      Links     : String_Vectors.Vector;
      Shadowed  : aliased String_Vectors.Vector;
   end record;

end Devices;
