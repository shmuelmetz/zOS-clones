--  t_concatenation.adb -- what a concatenation does, from framework.md 4.1.
--  A concatenation is an ordered list of libraries, searched in turn; it is
--  not a library itself. This holds it to the rules that say what happens
--  when more than one part answers to a name, where a write belongs, and
--  what a part that is itself a concatenation does. It calls Concatenations
--  rather than driving pdsutil and parsing its report (framework.md section
--  8, rule 13).
--
--  Written by Claude (Opus 5) for the zOS-clones project, 30 December 2026.

with Ada.Command_Line;  use Ada.Command_Line;
with Ada.Directories;   use Ada.Directories;
with Checks;            use Checks;
with Concatenations;
with Diagnostics;
with Libraries;
with Libraries.PDS;
with Members;
with Sources;
with Sources.Member;

procedure T_Concatenation is

   Work : constant String :=
     Compose (Compose (Compose (Compose (Current_Directory, "build"), "pds"),
                       "tests"),
              "concatenation");

   Plain : constant Members.Member_Attributes := (others => <>);

   --  Three libraries, each holding a member of its own and one name that
   --  more than one of them answers to.
   First_Path  : constant String := Compose (Work, "FIRST");
   Second_Path : constant String := Compose (Work, "SECOND");
   Third_Path  : constant String := Compose (Work, "THIRD");

   procedure Make_Library (Path : String; Own : String; Shared : String) is
   begin
      Create_Path (Path);
      declare
         --  A handle is limited and carries its path as a discriminant, so
         --  it is opened where it is declared and never assigned to.
         L : Libraries.PDS.Handle := Libraries.PDS.Open (Path);
      begin
         Libraries.Add_Member
           (Libraries.Library'Class (L), Own, "the " & Own & " member" &
            ASCII.LF, Plain);
         Libraries.Add_Member
           (Libraries.Library'Class (L), Shared, "SHARED from " & Own &
            ASCII.LF, Plain);
         Libraries.Save (Libraries.Library'Class (L));
      end;
   end Make_Library;

begin
   if Exists (Work) then
      Delete_Tree (Work);
   end if;
   Create_Path (Work);
   Make_Library (First_Path, "ALPHA", "SHARED");
   Make_Library (Second_Path, "BETA", "SHARED");
   Make_Library (Third_Path, "GAMMA", "SHARED");

   declare
      First  : aliased Libraries.PDS.Handle :=
        Libraries.PDS.Open (First_Path);
      Second : aliased Libraries.PDS.Handle :=
        Libraries.PDS.Open (Second_Path);
      Third  : aliased Libraries.PDS.Handle :=
        Libraries.PDS.Open (Third_Path);

      Chain  : aliased Concatenations.Chain;
      Nested : aliased Concatenations.Chain;
   begin
      Concatenations.Append (Chain, First'Unchecked_Access);
      Concatenations.Append (Chain, Second'Unchecked_Access);

      ------------------------------------------------------------------
      --  The parts, in the order they were given: a concatenation is
      --  ordered, and the order is the search order.
      ------------------------------------------------------------------
      Check ("a concatenation has the parts it was given",
             Concatenations.Part_Count (Chain), 2);
      Check ("each part says what sort it is",
             Concatenations.Part_Sort'Image
               (Concatenations.Sort_Of_Part (Chain, 1)),
             Concatenations.Part_Sort'Image (Concatenations.A_Library));
      Check ("and what kind of library it is",
             Concatenations.Part_Kind (Chain, 1), "pds");

      ------------------------------------------------------------------
      --  The first part holding a name wins, as on z/OS, and a name in
      --  more than one part is reported once -- from the part that wins.
      ------------------------------------------------------------------
      Check ("a name only the first part holds is found there",
             Concatenations.Part_Holding (Chain, "ALPHA"), 1);
      Check ("a name only the second part holds is found there",
             Concatenations.Part_Holding (Chain, "BETA"), 2);
      Check ("a name both hold is the first part's",
             Concatenations.Part_Holding (Chain, "SHARED"), 1);
      Check ("and its content is the first part's",
             Concatenations.Content (Chain, "SHARED"),
             "SHARED from ALPHA" & ASCII.LF);
      Check ("more than one part answers to it",
             Concatenations.Parts_Holding (Chain, "SHARED"), 2);
      Check ("the next part holding it can be asked for",
             Concatenations.Next_Part_Holding (Chain, "SHARED", After => 1), 2);
      Check ("after the last there is none",
             Concatenations.Next_Part_Holding (Chain, "SHARED", After => 2), 0);

      ------------------------------------------------------------------
      --  The members of a concatenation: every name once, in the search
      --  order, with a shadowed name not repeated.
      ------------------------------------------------------------------
      Check ("a shadowed name is counted once",
             Concatenations.Member_Count (Chain), 3);
      Check ("the first part's members come first",
             Concatenations.Member_Name (Chain, 1), "ALPHA");
      Check ("a name it holds is held",
             Concatenations.Has_Member (Chain, "beta"), True);
      Check ("names are matched caselessly, as in a library",
             Concatenations.Canonical_Name (Chain, "beta"), "BETA");
      Check ("a name no part holds is not held",
             Concatenations.Has_Member (Chain, "NOSUCH"), False);

      ------------------------------------------------------------------
      --  Space is per part: the parts may sit on different file systems,
      --  each allocating in units of its own, so there is no one number
      --  for the chain.
      ------------------------------------------------------------------
      declare
         S : constant Libraries.Space := Concatenations.Part_Space (Chain, 1);
      begin
         Check ("a part's space is the part's own",
                S.Level, Libraries.Space_Level);
      end;

      ------------------------------------------------------------------
      --  A part that is itself a concatenation: the chain is searched
      --  through it, in its own order, and it says what sort it is.
      ------------------------------------------------------------------
      Concatenations.Append (Nested, Third'Unchecked_Access);
      Concatenations.Append (Chain, Nested'Unchecked_Access);

      Check ("a concatenation can be a part of one",
             Concatenations.Part_Count (Chain), 3);
      Check ("and says it is one",
             Concatenations.Part_Sort'Image
               (Concatenations.Sort_Of_Part (Chain, 3)),
             Concatenations.Part_Sort'Image (Concatenations.A_Concatenation));
      Check ("a member of the nested chain is found through it",
             Concatenations.Has_Member (Chain, "GAMMA"), True);
      Check ("and its content comes from the library that holds it",
             Concatenations.Content (Chain, "GAMMA"),
             "the GAMMA member" & ASCII.LF);
      Check ("the name every part holds is still the first part's",
             Concatenations.Content (Chain, "SHARED"),
             "SHARED from ALPHA" & ASCII.LF);
      Check ("now held by three parts",
             Concatenations.Parts_Holding (Chain, "SHARED"), 3);

      ------------------------------------------------------------------
      --  A member read as a source: the octets come from the part that
      --  won, and the member knows which member it is.
      ------------------------------------------------------------------
      declare
         S : constant Sources.Member.Handle :=
           Sources.Member.Open (Chain'Unchecked_Access, "SHARED");
         Which : Sources.Source'Class renames Sources.Source'Class (S);
      begin
         Check ("a member of a concatenation says what kind it is",
                Sources.Kind (Which), "concatenation member");
         Check ("and which member it is", Sources.Name (Which), "SHARED");
         Check ("its text is the winning part's",
                Sources.Line_Text (Which, 1), "SHARED from ALPHA");
      end;

      ------------------------------------------------------------------
      --  What is refused: a name no part holds, named in the refusal.
      ------------------------------------------------------------------
      declare
         function Try_Content return String is
           (Concatenations.Content (Chain, "NOSUCH"));
      begin
         declare
            Got : constant String := Try_Content;
         begin
            pragma Unreferenced (Got);
            Failed_To_Raise ("a name no part holds is refused");
         end;
      exception
         when E : Libraries.Not_Found =>
            Check_Said ("the refusal names the member asked for",
                        Diagnostics.Text_Of (E), "NOSUCH");
      end;

   end;

   Set_Exit_Status (if Any_Failed then 1 else 0);
end T_Concatenation;
