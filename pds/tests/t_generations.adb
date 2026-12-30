--  t_generations.adb -- a member's generations: how many a library keeps,
--  what a generation holds, recovering one, and what is refused. It calls
--  Libraries.PDS rather than driving pdsutil and parsing its report
--  (framework.md section 8, rule 13).
--
--  A generation lives in a file beside the member, named for it, and the
--  library keeps as many as its definition allows. Nothing here reads those
--  file names: the library is asked, because the names are its business and
--  changed once already (positional to numbered, 28 December 2026).
--
--  Written by Claude (Opus 5) for the zOS-clones project, 30 December 2026.

with Ada.Command_Line;  use Ada.Command_Line;
with Ada.Directories;   use Ada.Directories;
with Checks;            use Checks;
with Diagnostics;
with Libraries;
with Libraries.PDS;
with Members;

procedure T_Generations is

   Work : constant String :=
     Compose (Compose (Compose (Compose (Current_Directory, "build"), "pds"),
                       "tests"),
              "generations");

   Plain : constant Members.Member_Attributes := (others => <>);

   Lib_Path : constant String := Compose (Work, "LIB");

   function Content_Of (L : Libraries.PDS.Handle; Name : String)
      return String is
     (Libraries.Content (Libraries.Library'Class (L), Name));

begin
   if Exists (Work) then
      Delete_Tree (Work);
   end if;
   Create_Path (Lib_Path);

   ------------------------------------------------------------------
   --  A library keeps as many generations as its definition says, the
   --  current copy included. One means the current copy alone.
   ------------------------------------------------------------------
   declare
      L : Libraries.PDS.Handle := Libraries.PDS.Open (Lib_Path);
   begin
      Check ("a library records no number of generations to begin with",
             Libraries.PDS.Maximum_Generations (L), 0);

      Libraries.PDS.Set_Maximum_Generations (L, 1);
      Libraries.Add_Member
        (Libraries.Library'Class (L), "ALPHA", "first" & ASCII.LF, Plain);
      Libraries.Replace_Member
        (Libraries.Library'Class (L), "ALPHA", "second" & ASCII.LF, Plain);

      Check ("keeping one generation keeps the current copy alone",
             Libraries.PDS.Generation_Count (L, "ALPHA"), 0);
      Check ("and the current copy is the new content",
             Content_Of (L, "ALPHA"), "second" & ASCII.LF);
   end;

   ------------------------------------------------------------------
   --  Keeping three: each replacement pushes the current copy back a
   --  place, and what falls past the third rolls off.
   ------------------------------------------------------------------
   declare
      L : Libraries.PDS.Handle := Libraries.PDS.Open (Lib_Path);
   begin
      Libraries.PDS.Set_Maximum_Generations (L, 3);
      Libraries.Add_Member
        (Libraries.Library'Class (L), "BETA", "one" & ASCII.LF, Plain);
      Check ("a member just added has no generations",
             Libraries.PDS.Generation_Count (L, "BETA"), 0);

      Libraries.Replace_Member
        (Libraries.Library'Class (L), "BETA", "two" & ASCII.LF, Plain);
      Check ("a replacement makes the copy that was current a generation",
             Libraries.PDS.Generation_Count (L, "BETA"), 1);
      Check ("generation 1 is the copy that was current",
             Libraries.PDS.Generation_Content (L, "BETA", 1),
             "one" & ASCII.LF);

      Libraries.Replace_Member
        (Libraries.Library'Class (L), "BETA", "three" & ASCII.LF, Plain);
      Check ("a second replacement makes two",
             Libraries.PDS.Generation_Count (L, "BETA"), 2);
      Check ("generation 1 is the latest of them",
             Libraries.PDS.Generation_Content (L, "BETA", 1),
             "two" & ASCII.LF);
      Check ("and generation 2 the one before it",
             Libraries.PDS.Generation_Content (L, "BETA", 2),
             "one" & ASCII.LF);

      --  A third replacement fills the definition; a fourth rolls the
      --  oldest off, because the library holds what it promises and no more.
      Libraries.Replace_Member
        (Libraries.Library'Class (L), "BETA", "four" & ASCII.LF, Plain);
      Check ("keeping three, two generations is the most there can be",
             Libraries.PDS.Generation_Count (L, "BETA"), 2);
      Check ("the oldest rolled off",
             Libraries.PDS.Generation_Content (L, "BETA", 2),
             "two" & ASCII.LF);
      Check ("and the current copy is the newest content",
             Content_Of (L, "BETA"), "four" & ASCII.LF);
   end;

   ------------------------------------------------------------------
   --  Recovering a generation makes it the current copy. It is not
   --  copied into place: the two files change names, so a library
   --  keeping three generations holds three distinct copies and not
   --  two with a twin.
   ------------------------------------------------------------------
   declare
      L : Libraries.PDS.Handle := Libraries.PDS.Open (Lib_Path);
   begin
      Libraries.PDS.Set_Maximum_Generations (L, 3);
      Libraries.Add_Member
        (Libraries.Library'Class (L), "GAMMA", "a" & ASCII.LF, Plain);
      Libraries.Replace_Member
        (Libraries.Library'Class (L), "GAMMA", "b" & ASCII.LF, Plain);
      Libraries.Replace_Member
        (Libraries.Library'Class (L), "GAMMA", "c" & ASCII.LF, Plain);

      Libraries.PDS.Recover_Generation (L, "GAMMA", 1);
      Check ("recovering generation 1 makes it the current copy",
             Content_Of (L, "GAMMA"), "b" & ASCII.LF);
      Check ("the copy that was current became a generation",
             Libraries.PDS.Generation_Content (L, "GAMMA", 1),
             "c" & ASCII.LF);
      Check ("and the recovered content is not in two places at once",
             Libraries.PDS.Generation_Content (L, "GAMMA", 2),
             "a" & ASCII.LF);
      Check ("the count is what the definition allows",
             Libraries.PDS.Generation_Count (L, "GAMMA"), 2);
   end;

   ------------------------------------------------------------------
   --  A member's history goes with the member.
   ------------------------------------------------------------------
   declare
      L : Libraries.PDS.Handle := Libraries.PDS.Open (Lib_Path);
   begin
      Libraries.PDS.Set_Maximum_Generations (L, 3);
      Libraries.Add_Member
        (Libraries.Library'Class (L), "DELTA", "x" & ASCII.LF, Plain);
      Libraries.Replace_Member
        (Libraries.Library'Class (L), "DELTA", "y" & ASCII.LF, Plain);
      Check ("the member has a generation to lose",
             Libraries.PDS.Generation_Count (L, "DELTA"), 1);

      Libraries.Delete_Member (Libraries.Library'Class (L), "DELTA");
      Libraries.Add_Member
        (Libraries.Library'Class (L), "DELTA", "fresh" & ASCII.LF, Plain);
      Check ("a member added again starts with no history",
             Libraries.PDS.Generation_Count (L, "DELTA"), 0);
      Check ("and holds what it was given",
             Content_Of (L, "DELTA"), "fresh" & ASCII.LF);
   end;

   ------------------------------------------------------------------
   --  What is refused: a generation the library does not keep, and
   --  the refusal says how many there are and how many are allowed.
   ------------------------------------------------------------------
   declare
      L : Libraries.PDS.Handle := Libraries.PDS.Open (Lib_Path);

      function Try_Generation (Back : Positive) return String is
        (Libraries.PDS.Generation_Content (L, "EPSILON", Back));

      procedure Try_Recover (Back : Positive) is
      begin
         Libraries.PDS.Recover_Generation (L, "EPSILON", Back);
      end Try_Recover;
   begin
      Libraries.PDS.Set_Maximum_Generations (L, 2);
      Libraries.Add_Member
        (Libraries.Library'Class (L), "EPSILON", "only" & ASCII.LF, Plain);

      begin
         declare
            Got : constant String := Try_Generation (1);
         begin
            pragma Unreferenced (Got);
            Failed_To_Raise ("a generation that is not kept is refused");
         end;
      exception
         when E : Libraries.PDS.No_Such_Generation =>
            declare
               Said : constant String := Diagnostics.Text_Of (E);
            begin
               Check_Said ("the refusal names the member", Said, "EPSILON");
               Check_Said ("and says how many are kept", Said, "generations");
               Check_Said ("and which one was asked for", Said, "generation");
            end;
      end;

      begin
         Try_Recover (1);
         Failed_To_Raise ("recovering one that is not kept is refused too");
      exception
         when Libraries.PDS.No_Such_Generation =>
            Check ("and the member is as it was",
                   Content_Of (L, "EPSILON"), "only" & ASCII.LF);
      end;

      begin
         declare
            Count : constant Natural :=
              Libraries.PDS.Generation_Count (L, "NOSUCH");
         begin
            pragma Unreferenced (Count);
            Failed_To_Raise ("generations of a member there is not");
         end;
      exception
         when E : Libraries.Not_Found =>
            Check_Said ("the refusal names the member asked for",
                        Diagnostics.Text_Of (E), "NOSUCH");
      end;
   end;

   Set_Exit_Status (if Any_Failed then 1 else 0);
end T_Generations;
