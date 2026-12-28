--  pdsutil -- the command that exercises the Libraries package, and the
--  way the ooRexx tests reach it.
--
--    pdsutil --list <library>
--    pdsutil --show <library> <member>
--    pdsutil --set  <library> <member> <field>=<value> ...
--
--  Fields for --set: version, modification, created, changed, initial,
--  current, modified, userid, recfm, lrecl, codepage, codepage-origin.
--  A value of "." sets the field back to not known.
--
--  Written by Claude (Opus 5) for the zOS-clones project, 27 December 2026.

with Ada.Command_Line;
with Ada.Text_IO;
with Ada.Exceptions;
with Ada.Strings.Fixed;
with Ada.Calendar.Formatting;
with Libraries;

procedure Pdsutil is

   use Ada.Text_IO;
   use type Libraries.Count;
   use type Libraries.Code_Page_Origin;

   Absent : constant String := ".";

   procedure Usage is
   begin
      Put_Line (Standard_Error, "usage:");
      Put_Line (Standard_Error, "  pdsutil --list <library>");
      Put_Line (Standard_Error, "  pdsutil --show <library> <member>");
      Put_Line (Standard_Error,
                "  pdsutil --set  <library> <member> <field>=<value> ...");
      Ada.Command_Line.Set_Exit_Status (2);
   end Usage;

   function Image (C : Libraries.Count) return String is
     (if C = Libraries.Unknown_Count then "unknown"
      else Ada.Strings.Fixed.Trim
             (Libraries.Count'Image (C), Ada.Strings.Both));

   procedure Show (L : Libraries.Library; Name : String) is
      A : constant Libraries.Member_Attributes := Libraries.Attributes (L, Name);
   begin
      --  The spelling the library holds, not the one typed on the command
      --  line: a caseless match must not hide which case is recorded.
      Put_Line ("member          " & Libraries.Canonical_Name (L, Name));
      Put_Line ("statistics      " & (if A.Has_Stats then "yes" else "none"));
      Put_Line ("version         " & Image (A.Stats.Version));
      Put_Line ("modification    " & Image (A.Stats.Modification));
      Put_Line ("created         " &
                (if A.Stats.Has_Created
                 then Ada.Calendar.Formatting.Image (A.Stats.Created)
                 else "unknown"));
      Put_Line ("changed         " &
                (if A.Stats.Has_Changed
                 then Ada.Calendar.Formatting.Image (A.Stats.Changed)
                 else "unknown"));
      Put_Line ("initial         " & Image (A.Stats.Initial_Lines));
      Put_Line ("current         " & Image (A.Stats.Current_Lines));
      Put_Line ("modified        " & Image (A.Stats.Modified_Lines));
      Put_Line ("userid          " &
                (if A.Stats.Userid_Length = 0 then "unknown"
                 else A.Stats.Userid (1 .. A.Stats.Userid_Length)));
      Put_Line ("recfm           " &
                (case A.Format is
                    when Libraries.Fixed       => "F",
                    when Libraries.Variable    => "V",
                    when Libraries.Undefined   => "U",
                    when Libraries.Unspecified => "unspecified"));
      Put_Line ("lrecl           " &
                (if A.Length = 0 then "unspecified"
                 else Ada.Strings.Fixed.Trim
                        (Natural'Image (A.Length), Ada.Strings.Both)));
      Put_Line ("codepage        " &
                (if A.Page_Length = 0 then "unset"
                 else A.Page (1 .. A.Page_Length)));
      Put_Line ("codepage-origin " &
                (case A.Page_Origin is
                    when Libraries.Unset           => "unset",
                    when Libraries.Recorded        => "recorded",
                    when Libraries.From_Attribute  => "attribute",
                    when Libraries.Default_Applied => "default"));
      Put_Line ("codepage-conflict " &
                (if A.Page_Disagrees then "yes" else "no"));
      Put_Line ("attribute-page  " &
                (if A.Attribute_Length = 0 then "none"
                 else A.Attribute_Page (1 .. A.Attribute_Length)));
      Put_Line ("path            " & Libraries.Member_Path (L, Name));
   end Show;

   procedure Apply
     (A : in out Libraries.Member_Attributes; Field, Value : String)
   is
      Clearing : constant Boolean := Value = Absent;

      function As_Count return Libraries.Count is
        (if Clearing then Libraries.Unknown_Count
         else Libraries.Count'Value (Value));
   begin
      if Field = "version" then
         A.Stats.Version := As_Count;
      elsif Field = "modification" then
         A.Stats.Modification := As_Count;
      elsif Field = "initial" then
         A.Stats.Initial_Lines := As_Count;
      elsif Field = "current" then
         A.Stats.Current_Lines := As_Count;
      elsif Field = "modified" then
         A.Stats.Modified_Lines := As_Count;
      elsif Field = "created" then
         A.Stats.Has_Created := not Clearing;
         if not Clearing then
            A.Stats.Created := Ada.Calendar.Formatting.Value (Value);
         end if;
      elsif Field = "changed" then
         A.Stats.Has_Changed := not Clearing;
         if not Clearing then
            A.Stats.Changed := Ada.Calendar.Formatting.Value (Value);
         end if;
      elsif Field = "userid" then
         if Clearing then
            A.Stats.Userid_Length := 0;
         else
            A.Stats.Userid (1 .. Value'Length) := Value;
            A.Stats.Userid_Length := Value'Length;
         end if;
      elsif Field = "recfm" then
         A.Format := (if Clearing then Libraries.Unspecified
                      elsif Value = "F" then Libraries.Fixed
                      elsif Value = "V" then Libraries.Variable
                      elsif Value = "U" then Libraries.Undefined
                      else raise Constraint_Error
                             with "recfm must be F, V or U, not " & Value);
      elsif Field = "lrecl" then
         A.Length := (if Clearing then 0 else Natural'Value (Value));
      elsif Field = "codepage" then
         if Clearing then
            A.Page_Length := 0;
            A.Page_Origin := Libraries.Unset;
         else
            A.Page (1 .. Value'Length) := Value;
            A.Page_Length := Value'Length;
            if A.Page_Origin = Libraries.Unset then
               A.Page_Origin := Libraries.Recorded;
            end if;
         end if;
      elsif Field = "codepage-origin" then
         A.Page_Origin := (if Value = "default" then Libraries.Default_Applied
                           elsif Value = "recorded" then Libraries.Recorded
                           elsif Clearing then Libraries.Unset
                           else raise Constraint_Error
                                  with "codepage-origin must be recorded, "
                                       & "default or ., not " & Value);
      else
         raise Constraint_Error with "there is no field named " & Field;
      end if;

      A.Has_Stats := A.Stats.Version /= Libraries.Unknown_Count
                     or else A.Stats.Has_Changed
                     or else A.Stats.Current_Lines /= Libraries.Unknown_Count;
   end Apply;

begin
   if Ada.Command_Line.Argument_Count < 2 then
      Usage;
      return;
   end if;

   declare
      Command : constant String := Ada.Command_Line.Argument (1);
      Path    : constant String := Ada.Command_Line.Argument (2);
   begin
      if Command = "--list" then
         declare
            L : constant Libraries.Library := Libraries.Open (Path);
         begin
            for I in 1 .. Libraries.Member_Count (L) loop
               declare
                  Name : constant String := Libraries.Member_Name (L, I);
                  A    : constant Libraries.Member_Attributes :=
                    Libraries.Attributes (L, Name);
               begin
                  Put_Line (Name & " " &
                            (if A.Has_Stats then "stats" else "no-stats"));
               end;
            end loop;
         end;

      elsif Command = "--show" then
         if Ada.Command_Line.Argument_Count < 3 then
            Usage;
            return;
         end if;
         declare
            L : constant Libraries.Library := Libraries.Open (Path);
         begin
            Put_Line ("attributes      " &
                      (if Libraries.Attributes_Available (L)
                       then "available" else "unavailable"));
            Show (L, Ada.Command_Line.Argument (3));
         end;

      elsif Command = "--set" then
         if Ada.Command_Line.Argument_Count < 4 then
            Usage;
            return;
         end if;
         declare
            L      : Libraries.Library := Libraries.Open (Path);
            Member : constant String := Ada.Command_Line.Argument (3);
            A      : Libraries.Member_Attributes :=
              Libraries.Attributes (L, Member);
         begin
            for I in 4 .. Ada.Command_Line.Argument_Count loop
               declare
                  Pair : constant String := Ada.Command_Line.Argument (I);
                  At_Eq : constant Natural :=
                    Ada.Strings.Fixed.Index (Pair, "=");
               begin
                  if At_Eq = 0 then
                     raise Constraint_Error
                       with "expected field=value, not " & Pair;
                  end if;
                  Apply (A,
                         Pair (Pair'First .. At_Eq - 1),
                         Pair (At_Eq + 1 .. Pair'Last));
               end;
            end loop;
            Libraries.Set_Attributes (L, Member, A);
            Libraries.Save (L);
         end;

      else
         Usage;
         return;
      end if;
   end;

exception
   when E : Libraries.Not_Found | Libraries.Malformed
          | Libraries.Not_A_Library =>
      Put_Line (Standard_Error, Ada.Exceptions.Exception_Message (E));
      Ada.Command_Line.Set_Exit_Status (1);
   when E : others =>
      Put_Line (Standard_Error,
                Ada.Exceptions.Exception_Name (E) & ": " &
                Ada.Exceptions.Exception_Message (E));
      Ada.Command_Line.Set_Exit_Status (1);
end Pdsutil;
