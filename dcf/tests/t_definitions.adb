--  t_definitions.adb -- the Definitions component: a macro's name, its lines,
--  their subscripts and the order they run in. It calls the package
--  (framework.md section 8, rule 13).
--
--  Written by Claude (Opus 5) for the zOS-clones project, 30 December 2026.

with Ada.Command_Line;  use Ada.Command_Line;
with Checks;            use Checks;
with Diagnostics;
with Dcf_Definitions;

procedure T_Definitions is

   function Plain (Text : Wide_Wide_String) return String is
      Result : String (1 .. Text'Length);
      At_Now : Natural := 0;
   begin
      for C of Text loop
         At_Now := At_Now + 1;
         Result (At_Now) :=
           (if Wide_Wide_Character'Pos (C) < 128
            then Character'Val (Wide_Wide_Character'Pos (C))
            else '?');
      end loop;
      return Result;
   end Plain;

   --  A refusal raised in a declaration escapes the block's own handler, so
   --  each is reached through a call.
   procedure Try_Define (T : in out Dcf_Definitions.Table;
                         Name : Wide_Wide_String) is
   begin
      Dcf_Definitions.Add_Line (T, Name, ".sk");
      raise Program_Error with "a name that should be refused was defined";
   end Try_Define;

   procedure Try_Line (T : Dcf_Definitions.Table;
                       Name : Wide_Wide_String; Index : Positive) is
      L : constant Wide_Wide_String := Dcf_Definitions.Line (T, Name, Index);
      pragma Unreferenced (L);
   begin
      raise Program_Error with "a line that is not there answered text";
   end Try_Line;

   procedure Try_Count (T : Dcf_Definitions.Table; Name : Wide_Wide_String) is
      N : constant Natural := Dcf_Definitions.Line_Count (T, Name);
      pragma Unreferenced (N);
   begin
      raise Program_Error with "a macro nobody defined answered a count";
   end Try_Count;

   T : Dcf_Definitions.Table;

begin
   Dcf_Definitions.Start (T);

   Check ("a table starts with nothing in it", Dcf_Definitions.Count (T), 0);
   Check ("and no macro defined", Dcf_Definitions.Is_Defined (T, "para"),
          False);

   ------------------------------------------------------------------
   --  The one-line and inline forms: lines with no subscripts of
   --  their own, generated "using an increment of 10, starting at 10".
   ------------------------------------------------------------------
   Dcf_Definitions.Add_Line (T, "para", ".sk");
   Dcf_Definitions.Add_Line (T, "para", ".in 3 for 2");
   Dcf_Definitions.Add_Line (T, "para", "&*");

   Check ("a macro with lines is defined",
          Dcf_Definitions.Is_Defined (T, "para"), True);
   Check ("holding the lines it was given",
          Dcf_Definitions.Line_Count (T, "para"), 3);
   Check ("in the order they arrived",
          Plain (Dcf_Definitions.Line (T, "para", 1)), ".sk");
   Check ("the second too",
          Plain (Dcf_Definitions.Line (T, "para", 2)), ".in 3 for 2");
   Check ("and a line is held as it was written, symbol and all",
          Plain (Dcf_Definitions.Line (T, "para", 3)), "&*");

   Check ("a generated subscript starts at ten",
          Natural (Dcf_Definitions.Subscript_Of (T, "para", 1)), 10);
   Check ("and goes up by ten",
          Natural (Dcf_Definitions.Subscript_Of (T, "para", 2)), 20);
   Check ("and again",
          Natural (Dcf_Definitions.Subscript_Of (T, "para", 3)), 30);

   ------------------------------------------------------------------
   --  "the macro name ABC is the same as the macro name abc".
   ------------------------------------------------------------------
   Check ("a macro name is case-blind",
          Dcf_Definitions.Is_Defined (T, "PARA"), True);
   Check ("however it is written",
          Dcf_Definitions.Is_Defined (T, "Para"), True);
   Check ("and the same macro is found, not a second one",
          Dcf_Definitions.Count (T), 1);
   Dcf_Definitions.Add_Line (T, "PARA", ".rc 8 off");
   Check ("a line added under another spelling goes to the same macro",
          Dcf_Definitions.Line_Count (T, "para"), 4);

   ------------------------------------------------------------------
   --  The subscripted form: a document's own numbers, in any order,
   --  and the macro runs in SUBSCRIPT order whatever order they
   --  arrived in.
   ------------------------------------------------------------------
   Dcf_Definitions.Define_Line (T, "head", 15, ".us &*");
   Dcf_Definitions.Define_Line (T, "head", 5, ".sk 2");
   Dcf_Definitions.Define_Line (T, "head", 10, ".ce");

   Check ("lines defined out of order run in subscript order",
          Plain (Dcf_Definitions.Line (T, "head", 1)), ".sk 2");
   Check ("the second in that order",
          Plain (Dcf_Definitions.Line (T, "head", 2)), ".ce");
   Check ("and the third",
          Plain (Dcf_Definitions.Line (T, "head", 3)), ".us &*");
   Check ("each carrying the subscript it was given",
          Natural (Dcf_Definitions.Subscript_Of (T, "head", 1)), 5);
   Check ("so trace=macro can print it",
          Natural (Dcf_Definitions.Subscript_Of (T, "head", 3)), 15);

   --  "without having to respecify the entire macro definition":
   --  .dm head(10) /.in 5 for 1 replaces that one line.
   Dcf_Definitions.Define_Line (T, "head", 10, ".in 5 for 1");
   Check ("a subscript already taken is replaced",
          Plain (Dcf_Definitions.Line (T, "head", 2)), ".in 5 for 1");
   Check ("and no line is added",
          Dcf_Definitions.Line_Count (T, "head"), 3);

   --  .dm head(12) /.kp 6 puts a line between 10 and 15.
   Dcf_Definitions.Define_Line (T, "head", 12, ".kp 6");
   Check ("a subscript between two others is inserted between them",
          Dcf_Definitions.Line_Count (T, "head"), 4);
   Check ("in its place in the order",
          Plain (Dcf_Definitions.Line (T, "head", 3)), ".kp 6");
   Check ("with the later line after it",
          Plain (Dcf_Definitions.Line (T, "head", 4)), ".us &*");

   --  A generated subscript lands past the highest, never on one.
   Dcf_Definitions.Add_Line (T, "head", ".sk 1");
   Check ("a generated subscript goes past the highest line",
          Natural (Dcf_Definitions.Subscript_Of (T, "head", 5)), 20);
   Check ("and is the last line",
          Plain (Dcf_Definitions.Line (T, "head", 5)), ".sk 1");

   ------------------------------------------------------------------
   --  The inline form "requires that you completely define the macro
   --  each time", which is Clear and then the lines.
   ------------------------------------------------------------------
   Dcf_Definitions.Clear (T, "head");
   Check ("a cleared macro holds no lines",
          Dcf_Definitions.Line_Count (T, "head"), 0);
   Check ("but is still a defined name",
          Dcf_Definitions.Is_Defined (T, "head"), True);
   Dcf_Definitions.Add_Line (T, "head", ".ce &*");
   Check ("and takes its new definition from the start",
          Natural (Dcf_Definitions.Subscript_Of (T, "head", 1)), 10);

   --  Clearing a macro nobody defined is not an error: there is nothing to
   --  report and nothing to do.
   Dcf_Definitions.Clear (T, "nosuch");
   Check ("clearing a macro nobody defined does nothing",
          Dcf_Definitions.Is_Defined (T, "nosuch"), False);

   ------------------------------------------------------------------
   --  OFF deletes: ".DM name OFF" the macro, ".DM name(n) OFF" one
   --  line of it (SH35-0070-07, the OFF parameter).
   ------------------------------------------------------------------
   Dcf_Definitions.Define_Line (T, "gone", 10, ".sk");
   Dcf_Definitions.Define_Line (T, "gone", 20, ".ce");
   Dcf_Definitions.Define_Line (T, "gone", 30, ".us &*");
   --  Defined after it, so that deleting "gone" has to close the gap without
   --  losing this one: a stale entry would answer for a name nobody defined.
   Dcf_Definitions.Define_Line (T, "after", 10, ".ty still here");

   Dcf_Definitions.Delete_Line (T, "gone", 20);
   Check ("deleting a line leaves the others",
          Dcf_Definitions.Line_Count (T, "gone"), 2);
   Check ("and they keep the subscripts the document gave them",
          Natural (Dcf_Definitions.Subscript_Of (T, "gone", 2)), 30);
   Check ("with the line itself gone",
          Plain (Dcf_Definitions.Line (T, "gone", 2)), ".us &*");

   Dcf_Definitions.Delete_Line (T, "gone", 99);
   Check ("deleting a line that is not there does nothing",
          Dcf_Definitions.Line_Count (T, "gone"), 2);

   Dcf_Definitions.Delete (T, "gone");
   Check ("deleting a macro undefines the name",
          Dcf_Definitions.Is_Defined (T, "gone"), False);
   Check ("which is not the same as clearing it",
          Dcf_Definitions.Is_Defined (T, "head"), True);

   Dcf_Definitions.Delete (T, "nothinghere");
   Check ("deleting a macro nobody defined does nothing",
          Dcf_Definitions.Is_Defined (T, "nothinghere"), False);

   --  The macros after a deleted one are still found: a deletion closes the
   --  gap, and a stale entry would answer for a name nobody defined.
   Check ("the macros around it are untouched",
          Dcf_Definitions.Line_Count (T, "para"), 4);
   Check ("and the macro defined after it is still found",
          Dcf_Definitions.Is_Defined (T, "after"), True);
   Check ("with its line intact",
          Plain (Dcf_Definitions.Line (T, "after", 1)), ".ty still here");

   ------------------------------------------------------------------
   --  Macro text is characters, so a macro may be written in any
   --  script (design.md section 2.4).
   ------------------------------------------------------------------
   declare
      Hebrew_Line : constant Wide_Wide_String :=
        ".ty " & [Wide_Wide_Character'Val (16#05E9#),
                  Wide_Wide_Character'Val (16#05DC#),
                  Wide_Wide_Character'Val (16#05D5#),
                  Wide_Wide_Character'Val (16#05DD#)];
   begin
      Dcf_Definitions.Add_Line (T, "greet", Hebrew_Line);
      Check ("a macro line may be written in any script",
             Dcf_Definitions.Line (T, "greet", 1) = Hebrew_Line, True);
      Check ("and is held character for character",
             Dcf_Definitions.Line (T, "greet", 1)'Length, 8);
   end;

   ------------------------------------------------------------------
   --  A name is ten nonblank characters.
   ------------------------------------------------------------------
   Dcf_Definitions.Add_Line (T, "abcdefghij", ".sk");
   Check ("ten characters is a name",
          Dcf_Definitions.Is_Defined (T, "abcdefghij"), True);

   begin
      Try_Define (T, "abcdefghijk");
      Failed_To_Raise ("eleven is not");
   exception
      when E : Dcf_Definitions.Bad_Name =>
         Check_Said ("eleven is not", Diagnostics.Text_Of (E), "at most 10");
   end;

   begin
      Try_Define (T, "two words");
      Failed_To_Raise ("and neither is a name with a blank in it");
   exception
      when E : Dcf_Definitions.Bad_Name =>
         Check_Said ("and neither is a name with a blank in it",
                     Diagnostics.Text_Of (E), "blank");
   end;

   begin
      Try_Define (T, "");
      Failed_To_Raise ("nor no name at all");
   exception
      when E : Dcf_Definitions.Bad_Name =>
         Check_Said ("nor no name at all", Diagnostics.Text_Of (E), "empty");
   end;

   --  "The name can be the same as the two-letter name of a control word, in
   --  which case its definition supersedes the function of the control word."
   --  That is the mechanism, so it is not refused.
   Dcf_Definitions.Add_Line (T, "sk", ".ms off");
   Dcf_Definitions.Add_Line (T, "sk", ".ec .sk &*");
   Check ("a macro may carry a control word's name",
          Dcf_Definitions.Line_Count (T, "sk"), 2);
   Check ("which is how a document revises one",
          Plain (Dcf_Definitions.Line (T, "sk", 2)), ".ec .sk &*");

   ------------------------------------------------------------------
   --  What is not there says so, naming what was looked for.
   ------------------------------------------------------------------
   begin
      Try_Count (T, "nosuch");
      Failed_To_Raise ("a macro nobody defined has no lines");
   exception
      when E : Dcf_Definitions.No_Such_Macro =>
         Check_Said ("a macro nobody defined has no lines",
                     Diagnostics.Text_Of (E), "NOSUCH");
   end;

   begin
      Try_Line (T, "para", 9);
      Failed_To_Raise ("and a line past the last is refused");
   exception
      when E : Dcf_Definitions.No_Such_Line =>
         Check_Said ("and a line past the last is refused",
                     Diagnostics.Text_Of (E), "no line 9");
   end;

   Check ("the name is folded in what a diagnostic looked for",
          Plain (Dcf_Definitions.Folded ("para")), "PARA");

   ------------------------------------------------------------------
   --  Enough macros and lines to grow both arrays more than once.
   ------------------------------------------------------------------
   declare
      Before : constant Natural := Dcf_Definitions.Count (T);
   begin
      for I in 1 .. 100 loop
         Dcf_Definitions.Add_Line
           (T, "m" & Wide_Wide_Character'Val (48 + I / 100) &
               Wide_Wide_Character'Val (48 + (I / 10) mod 10) &
               Wide_Wide_Character'Val (48 + I mod 10),
            ".ty line");
      end loop;
      Check ("the table grows past its first size",
             Dcf_Definitions.Count (T), Before + 100);

      for I in 1 .. 50 loop
         Dcf_Definitions.Add_Line (T, "long", ".ty one more");
      end loop;
      Check ("and so does one macro's lines",
             Dcf_Definitions.Line_Count (T, "long"), 50);
      Check ("the last at its generated subscript",
             Natural (Dcf_Definitions.Subscript_Of (T, "long", 50)), 500);
      Check ("with the earlier macros intact",
             Dcf_Definitions.Line_Count (T, "para"), 4);
   end;

   Set_Exit_Status (if Any_Failed then 1 else 0);
end T_Definitions;
