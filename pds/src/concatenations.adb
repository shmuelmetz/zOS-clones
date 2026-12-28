--  Concatenations -- body. See concatenations.ads.

with Ada.Characters.Handling;
with Ada.Exceptions;
with System; use type System.Address;

package body Concatenations is

   function Lower (S : String) return String
     renames Ada.Characters.Handling.To_Lower;

   procedure Append (C : in out Chain; Part : Sources.Source_Access) is
   begin
      if C.Used = Maximum_Parts then
         Ada.Exceptions.Raise_Exception
           (Too_Many_Parts'Identity,
            "a concatenation takes at most" & Natural'Image (Maximum_Parts) &
            " parts");
      end if;
      if Part.all'Address = C'Address then
         Ada.Exceptions.Raise_Exception
           (Circular'Identity,
            "a concatenation cannot contain itself");
      end if;
      C.Used := C.Used + 1;
      C.Parts (C.Used) := Part;
   end Append;

   function Part_Count (C : Chain) return Natural is (C.Used);

   function Part_Kind (C : Chain; Index : Positive) return String is
   begin
      if Index > C.Used then
         Ada.Exceptions.Raise_Exception
           (Sources.Not_Found'Identity,
            "this concatenation has" & Natural'Image (C.Used) &
            " parts; there is no number" & Positive'Image (Index));
      end if;
      return C.Parts (Index).Kind;
   end Part_Kind;

   function Part_Holding (C : Chain; Name : String) return Natural is
   begin
      for I in 1 .. C.Used loop
         if C.Parts (I).Has_Member (Name) then
            return I;      --  the first part holding it wins, as on z/OS
         end if;
      end loop;
      return 0;
   end Part_Holding;

   overriding function Kind (C : Chain) return String is ("concatenation");

   overriding function Cannot_Represent (C : Chain) return String is
      --  The union, named part by part: a caller writing to a concatenation
      --  is writing to one of its parts, and needs to know which loses what.
      function Gather (From : Positive) return String is
         Mine : constant String := C.Parts (From).Cannot_Represent;
         Here : constant String :=
           (if Mine = "" then ""
            else C.Parts (From).Kind & ": " & Mine);
      begin
         if From = C.Used then
            return Here;
         elsif Here = "" then
            return Gather (From + 1);
         else
            declare
               Rest : constant String := Gather (From + 1);
            begin
               return (if Rest = "" then Here else Here & "; " & Rest);
            end;
         end if;
      end Gather;
   begin
      if C.Used = 0 then
         return "";
      end if;
      return Gather (1);
   end Cannot_Represent;

   --  A name is counted once, from the part that wins. Walking the parts
   --  twice -- once to count, once to fetch -- keeps the chain without a
   --  table of its own, so a part that changes underneath is not reported
   --  from stale notes.
   function Wins_Here
     (C : Chain; Part : Positive; Name : String) return Boolean is
   begin
      for I in 1 .. Part - 1 loop
         if C.Parts (I).Has_Member (Name) then
            return False;   --  an earlier part already answers to this name
         end if;
      end loop;
      return True;
   end Wins_Here;

   overriding function Member_Count (C : Chain) return Natural is
      Total : Natural := 0;
   begin
      for P in 1 .. C.Used loop
         for M in 1 .. C.Parts (P).Member_Count loop
            if Wins_Here (C, P, C.Parts (P).Member_Name (M)) then
               Total := Total + 1;
            end if;
         end loop;
      end loop;
      return Total;
   end Member_Count;

   overriding function Member_Name (C : Chain; Index : Positive)
      return String
   is
      Seen : Natural := 0;
   begin
      for P in 1 .. C.Used loop
         for M in 1 .. C.Parts (P).Member_Count loop
            declare
               Name : constant String := C.Parts (P).Member_Name (M);
            begin
               if Wins_Here (C, P, Name) then
                  Seen := Seen + 1;
                  if Seen = Index then
                     return Name;
                  end if;
               end if;
            end;
         end loop;
      end loop;
      Ada.Exceptions.Raise_Exception
        (Sources.Not_Found'Identity,
         "this concatenation holds" & Natural'Image (Member_Count (C)) &
         " members; there is no number" & Positive'Image (Index));
      return "";
   end Member_Name;

   overriding function Has_Member (C : Chain; Name : String) return Boolean is
     (Part_Holding (C, Name) /= 0);

   function Holder (C : Chain; Name : String) return Sources.Source_Access is
      I : constant Natural := Part_Holding (C, Name);
   begin
      if I = 0 then
         Ada.Exceptions.Raise_Exception
           (Sources.Not_Found'Identity,
            "no part of this concatenation has a member named """ &
            Name & """");
      end if;
      return C.Parts (I);
   end Holder;

   overriding function Canonical_Name (C : Chain; Name : String)
      return String is (Holder (C, Name).Canonical_Name (Name));

   --  From the part the member was found in: the attributes describe what was
   --  opened, not the first part of the list (framework.md 4.1).
   overriding function Attributes (C : Chain; Name : String)
      return Members.Member_Attributes
     is (Holder (C, Name).Attributes (Name));

   overriding function Content (C : Chain; Name : String) return String is
     (Holder (C, Name).Content (Name));

   pragma Unreferenced (Lower);

end Concatenations;
