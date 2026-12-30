--  t_symbols.adb -- the Symbols component: what a document may set, what it
--  may not, the characters the processor supplies, and a code-point
--  reference. It calls the package (framework.md section 8, rule 13).
--
--  Written by Claude (Opus 5) for the zOS-clones project, 30 December 2026.

with Ada.Command_Line;  use Ada.Command_Line;
with Checks;            use Checks;
with Diagnostics;
with Dcf_Symbols;

procedure T_Symbols is

   --  The suite asserts with Strings, and a value is characters, so what is
   --  compared is the ASCII of a value where it has one and its code points
   --  where it has not. Written here rather than taken from the package: a
   --  test that calls the thing it tests does not borrow its internals.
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

   function Code_Of (C : Wide_Wide_Character) return Natural is
     (Wide_Wide_Character'Pos (C));

   --  A refusal raised in a declaration escapes the block's own handler, so
   --  each is reached through a call.
   procedure Try_Set (T : in out Dcf_Symbols.Table;
                      Name : Wide_Wide_String; Value : Wide_Wide_String) is
   begin
      Dcf_Symbols.Set (T, Name, Value);
      raise Program_Error with "a name that should be refused was set";
   end Try_Set;

   procedure Try_Value (T : Dcf_Symbols.Table; Name : Wide_Wide_String) is
      V : constant Wide_Wide_String := Dcf_Symbols.Value_Of (T, Name);
      pragma Unreferenced (V);
   begin
      raise Program_Error with "a symbol nobody set answered a value";
   end Try_Value;

   procedure Try_Code_Point (Text : Wide_Wide_String) is
      C : constant Wide_Wide_Character :=
        Dcf_Symbols.Character_Of_Code_Point (Text);
      pragma Unreferenced (C);
   begin
      raise Program_Error with "a bad code point answered a character";
   end Try_Code_Point;

   procedure Try_Name (Name : Wide_Wide_String) is
      C : constant Wide_Wide_Character := Dcf_Symbols.Character_Of_Name (Name);
      pragma Unreferenced (C);
   begin
      raise Program_Error with "a Unicode name answered a character";
   end Try_Name;

   T : Dcf_Symbols.Table;

begin
   Dcf_Symbols.Start (T);

   ------------------------------------------------------------------
   --  What a document sets, and reads back.
   ------------------------------------------------------------------
   Dcf_Symbols.Set (T, "alef", "A");
   Check ("a symbol a document sets is set",
          Dcf_Symbols.Is_Set (T, "alef"), True);
   Check ("and reads back as what it was given",
          Plain (Dcf_Symbols.Value_Of (T, "alef")), "A");

   Dcf_Symbols.Set (T, "alef", "SECOND");
   Check ("setting it again replaces the value",
          Plain (Dcf_Symbols.Value_Of (T, "alef")), "SECOND");

   Dcf_Symbols.Set (T, "empty", "");
   Check ("a symbol may be set to nothing", Dcf_Symbols.Is_Set (T, "empty"),
          True);
   Check ("which is a value, not the absence of one",
          Dcf_Symbols.Length_Of (T, "empty"), 0);

   --  A document's own namespace is NOT folded: nothing says it is
   --  case-blind, and folding would merge two symbols it had kept apart.
   Dcf_Symbols.Set (T, "Alef", "CAPITAL");
   Check ("a document's symbols differ by case",
          Plain (Dcf_Symbols.Value_Of (T, "alef")), "SECOND");
   Check ("each keeping its own value",
          Plain (Dcf_Symbols.Value_Of (T, "Alef")), "CAPITAL");

   ------------------------------------------------------------------
   --  The length operator counts CHARACTERS, not octets (design.md
   --  section 2.4). The Hebrew below is two characters and four
   --  octets in UTF-8; a component holding octets would say four.
   ------------------------------------------------------------------
   declare
      Alef_Bet : constant Wide_Wide_String :=
        [Wide_Wide_Character'Val (16#05D0#),
         Wide_Wide_Character'Val (16#05D1#)];
   begin
      Dcf_Symbols.Set (T, "hebrew", Alef_Bet);
      Check ("a value is characters: two characters are two",
             Dcf_Symbols.Length_Of (T, "hebrew"), 2);
      Check ("and the characters are the ones given",
             Code_Of (Dcf_Symbols.Value_Of (T, "hebrew") (1)), 16#05D0#);
   end;

   --  Plane 1, which is why framework.md section 3 rules out the 16-bit type:
   --  a document needs Mathematical Alphanumeric Symbols.
   declare
      Fraktur : constant Wide_Wide_String :=
        [1 => Wide_Wide_Character'Val (16#1D504#)];
   begin
      Dcf_Symbols.Set (T, "fraktur", Fraktur);
      Check ("a character past the BMP is held",
             Code_Of (Dcf_Symbols.Value_Of (T, "fraktur") (1)), 16#1D504#);
      Check ("and counts as one character",
             Dcf_Symbols.Length_Of (T, "fraktur"), 1);
   end;

   ------------------------------------------------------------------
   --  $ is the processor's, and a document cannot take it. That is
   --  the whole point of the namespace: a supplied character cannot
   --  be hidden, and cannot hide a document's own symbol.
   ------------------------------------------------------------------
   begin
      Try_Set (T, "$RB", "MINE");
      Failed_To_Raise ("a document cannot set a $ name");
   exception
      when E : Dcf_Symbols.Reserved_Name =>
         Check_Said ("a document cannot set a $ name",
                     Diagnostics.Text_Of (E), "$RB");
         Check_Said ("and the refusal says why",
                     Diagnostics.Text_Of (E), "system");
   end;
   Check ("the supplied character is untouched",
          Code_Of (Dcf_Symbols.Value_Of (T, "$RB") (1)), 16#00A0#);

   --  A system symbol "exists only in an uppercase form" and a lowercase
   --  reference is folded before resolution (SH35-0070-07).
   Check ("a system symbol is found in lowercase",
          Dcf_Symbols.Is_Set (T, "$rb"), True);
   Check ("and answers the same character",
          Code_Of (Dcf_Symbols.Value_Of (T, "$rb") (1)), 16#00A0#);
   Check ("mixed case too", Dcf_Symbols.Is_Set (T, "$Figsp"), True);

   ------------------------------------------------------------------
   --  The characters document-processor.md section 3.2 names, each
   --  the character it names there.
   ------------------------------------------------------------------
   Check ("the figure space", Code_Of (Dcf_Symbols.Value_Of (T, "$FIGSP") (1)),
          16#2007#);
   Check ("the word joiner", Code_Of (Dcf_Symbols.Value_Of (T, "$WJ") (1)),
          16#2060#);
   Check ("the zero width joiner",
          Code_Of (Dcf_Symbols.Value_Of (T, "$ZWJ") (1)), 16#200D#);
   Check ("the zero width non-joiner",
          Code_Of (Dcf_Symbols.Value_Of (T, "$ZWNJ") (1)), 16#200C#);
   Check ("the soft hyphen", Code_Of (Dcf_Symbols.Value_Of (T, "$SHY") (1)),
          16#00AD#);
   Check ("the non-breaking hyphen",
          Code_Of (Dcf_Symbols.Value_Of (T, "$NBHY") (1)), 16#2011#);
   Check ("the right-to-left mark",
          Code_Of (Dcf_Symbols.Value_Of (T, "$RLM") (1)), 16#200F#);
   Check ("the left-to-right mark",
          Code_Of (Dcf_Symbols.Value_Of (T, "$LRM") (1)), 16#200E#);
   Check ("the en dash", Code_Of (Dcf_Symbols.Value_Of (T, "$NDASH") (1)),
          16#2013#);
   Check ("the em dash", Code_Of (Dcf_Symbols.Value_Of (T, "$MDASH") (1)),
          16#2014#);
   Check ("and no &$NBSP, since &$RB is already that character",
          Dcf_Symbols.Is_Set (T, "$NBSP"), False);

   ------------------------------------------------------------------
   --  A name is at most ten nonblank characters.
   ------------------------------------------------------------------
   Dcf_Symbols.Set (T, "abcdefghij", "TEN");
   Check ("ten characters is a name",
          Plain (Dcf_Symbols.Value_Of (T, "abcdefghij")), "TEN");

   begin
      Try_Set (T, "abcdefghijk", "ELEVEN");
      Failed_To_Raise ("eleven is not");
   exception
      when E : Dcf_Symbols.Bad_Name =>
         Check_Said ("eleven is not", Diagnostics.Text_Of (E), "at most 10");
   end;

   begin
      Try_Set (T, "two words", "SPACED");
      Failed_To_Raise ("a name with a blank in it is refused");
   exception
      when E : Dcf_Symbols.Bad_Name =>
         Check_Said ("a name with a blank in it is refused",
                     Diagnostics.Text_Of (E), "blank");
   end;

   begin
      Try_Set (T, "", "NAMELESS");
      Failed_To_Raise ("and so is no name at all");
   exception
      when E : Dcf_Symbols.Bad_Name =>
         Check_Said ("and so is no name at all",
                     Diagnostics.Text_Of (E), "empty");
   end;

   ------------------------------------------------------------------
   --  A symbol nobody set has no value, and says so rather than
   --  answering something.
   ------------------------------------------------------------------
   begin
      Try_Value (T, "nosuch");
      Failed_To_Raise ("a symbol nobody set has no value");
   exception
      when E : Dcf_Symbols.Undefined_Symbol =>
         Check_Said ("a symbol nobody set has no value",
                     Diagnostics.Text_Of (E), "nosuch");
   end;

   ------------------------------------------------------------------
   --  The pass a value was set on, since a document may branch on
   --  &$PASS and a value carries over from an earlier pass.
   ------------------------------------------------------------------
   Dcf_Symbols.Set (T, "onpass", "FIRST", Pass => 1);
   Check ("a value remembers the pass it was set on",
          Natural (Dcf_Symbols.Set_On (T, "onpass")), 1);
   Dcf_Symbols.Set (T, "onpass", "SECOND", Pass => 2);
   Check ("and the pass of the value in force",
          Natural (Dcf_Symbols.Set_On (T, "onpass")), 2);
   Check ("with the later value", Plain (Dcf_Symbols.Value_Of (T, "onpass")),
          "SECOND");

   ------------------------------------------------------------------
   --  &$U'05D0': a character by code point, "with or without a U+
   --  prefix" (document-processor.md section 3.1).
   ------------------------------------------------------------------
   Check ("a code point gives its character",
          Code_Of (Dcf_Symbols.Character_Of_Code_Point ("05D0")), 16#05D0#);
   Check ("the U+ prefix is allowed",
          Code_Of (Dcf_Symbols.Character_Of_Code_Point ("U+05D0")), 16#05D0#);
   Check ("lower case hexadecimal too",
          Code_Of (Dcf_Symbols.Character_Of_Code_Point ("05d0")), 16#05D0#);
   Check ("and a character past the BMP",
          Code_Of (Dcf_Symbols.Character_Of_Code_Point ("1D504")), 16#1D504#);
   Check ("the last code point is a code point",
          Code_Of (Dcf_Symbols.Character_Of_Code_Point ("10FFFF")),
          16#10FFFF#);

   begin
      Try_Code_Point ("110000");
      Failed_To_Raise ("past the last code point is refused");
   exception
      when E : Dcf_Symbols.Reference_Error =>
         Check_Said ("past the last code point is refused",
                     Diagnostics.Text_Of (E), "U+10FFFF");
   end;

   begin
      Try_Code_Point ("D800");
      Failed_To_Raise ("a surrogate is not a character");
   exception
      when E : Dcf_Symbols.Reference_Error =>
         Check_Said ("a surrogate is not a character",
                     Diagnostics.Text_Of (E), "surrogate");
   end;

   begin
      Try_Code_Point ("05G0");
      Failed_To_Raise ("and neither is something that is not hexadecimal");
   exception
      when E : Dcf_Symbols.Reference_Error =>
         Check_Said ("and neither is something that is not hexadecimal",
                     Diagnostics.Text_Of (E), "hexadecimal");
   end;

   begin
      Try_Code_Point ("U+");
      Failed_To_Raise ("a prefix with no digits is refused");
   exception
      when E : Dcf_Symbols.Reference_Error =>
         Check_Said ("a prefix with no digits is refused",
                     Diagnostics.Text_Of (E), "no digits");
   end;

   --  A very long string of digits is refused as past the last code point,
   --  not by overflowing on the way there.
   begin
      Try_Code_Point ("FFFFFFFFFFFFFFFFFFFF");
      Failed_To_Raise ("and so is a number too long to be one");
   exception
      when E : Dcf_Symbols.Reference_Error =>
         Check_Said ("and so is a number too long to be one",
                     Diagnostics.Text_Of (E), "U+10FFFF");
   end;

   ------------------------------------------------------------------
   --  &$N'HEBREW LETTER ALEF' is specified and not built: the lookup
   --  is ICU4C's. A caller is told what is missing, rather than told
   --  that the form is not a symbol.
   ------------------------------------------------------------------
   begin
      Try_Name ("HEBREW LETTER ALEF");
      Failed_To_Raise ("a character by name says what is missing");
   exception
      when E : Dcf_Symbols.Reference_Error =>
         Check_Said ("a character by name says what is missing",
                     Diagnostics.Text_Of (E), "ICU4C");
         Check_Said ("and what works today",
                     Diagnostics.Text_Of (E), "code point");
   end;

   ------------------------------------------------------------------
   --  Enough symbols to grow the table more than once.
   ------------------------------------------------------------------
   declare
      Before : constant Natural := Dcf_Symbols.Count (T);
   begin
      for I in 1 .. 200 loop
         Dcf_Symbols.Set
           (T, "s" & Wide_Wide_Character'Val (48 + I / 100) &
               Wide_Wide_Character'Val (48 + (I / 10) mod 10) &
               Wide_Wide_Character'Val (48 + I mod 10),
            "V" & Wide_Wide_Character'Val (48 + I mod 10));
      end loop;
      Check ("the table grows past its first size",
             Dcf_Symbols.Count (T), Before + 200);
      Check ("keeping what was in it", Dcf_Symbols.Is_Set (T, "$RB"), True);
      Check ("and the symbols it grew for",
             Plain (Dcf_Symbols.Value_Of (T, "s200")), "V0");
   end;

   Set_Exit_Status (if Any_Failed then 1 else 0);
end T_Symbols;
