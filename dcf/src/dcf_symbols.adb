--  Dcf_Symbols -- body. See dcf_symbols.ads.

with Diagnostics;
with Ada.Unchecked_Deallocation;
with Ada.Wide_Wide_Characters.Handling;

package body Dcf_Symbols is

   First_Size : constant := 64;

   procedure Free is
     new Ada.Unchecked_Deallocation (Wide_Wide_String, Value_Access);

   --  A diagnostic names what it read, and these names and values are
   --  characters, while a diagnostic is a String. Only the characters a
   --  diagnostic can carry are put in one: a name past Latin-1 is shown by
   --  its code points, which is worse than showing the name and better than
   --  showing octets that are not the name.
   function Shown (Text : Wide_Wide_String) return String is
      Digits_Of : constant String := "0123456789ABCDEF";

      --  Every code point fits "U+10FFFF", eight characters, so the longest
      --  the result can be is eight per character.
      Result : String (1 .. 8 * Text'Length);
      At_Now : Natural := 0;
      Plain  : Boolean := True;

      procedure Put (What : String) is
      begin
         Result (At_Now + 1 .. At_Now + What'Length) := What;
         At_Now := At_Now + What'Length;
      end Put;

      function Hex (Of_Code : Natural) return String is
        (if Of_Code < 16
         then [1 => Digits_Of (Of_Code + 1)]
         else Hex (Of_Code / 16) & Digits_Of (Of_Code mod 16 + 1));

   begin
      for C of Text loop
         if Wide_Wide_Character'Pos (C) > 126 then
            Plain := False;
         end if;
      end loop;

      for C of Text loop
         if Plain then
            Put ([1 => Character'Val (Wide_Wide_Character'Pos (C))]);
         else
            --  A name past ASCII is shown by its code points: a diagnostic is
            --  a String, and showing the octets of a name is not showing the
            --  name. Four digits at least, as Unicode writes them.
            declare
               Code : constant Natural := Wide_Wide_Character'Pos (C);
               Of_It : constant String := Hex (Code);
            begin
               Put ("U+");
               if Of_It'Length < 4 then
                  Put ([1 .. 4 - Of_It'Length => '0']);
               end if;
               Put (Of_It);
            end;
         end if;
      end loop;
      return Result (1 .. At_Now);
   end Shown;

   function Is_System (Name : Wide_Wide_String) return Boolean is
     (Name'Length > 0 and then Name (Name'First) = '$');

   --  A system symbol "exists only in an uppercase form" and a lowercase one
   --  is folded before resolution (SH35-0070-07). A document's own symbol is
   --  not folded: nothing says that namespace is case-blind, and folding it
   --  would merge two symbols a document had kept apart.
   function Resolved (Name : Wide_Wide_String) return Wide_Wide_String is
     (if Is_System (Name)
      then Ada.Wide_Wide_Characters.Handling.To_Upper (Name)
      else Name);

   procedure Check_Name (Name : Wide_Wide_String) is
   begin
      if Name'Length = 0 then
         Diagnostics.Fail
           (Bad_Name'Identity, "a symbol name cannot be empty");
      end if;
      if Name'Length > Name_Limit then
         Diagnostics.Fail
           (Bad_Name'Identity,
            "symbol name """ & Shown (Name) & """ is" &
            Natural'Image (Name'Length) & " characters; a name holds at most" &
            Natural'Image (Name_Limit));
      end if;
      for C of Name loop
         if C = ' ' then
            Diagnostics.Fail
              (Bad_Name'Identity,
               "symbol name """ & Shown (Name) & """ holds a blank; a name is" &
               " nonblank characters");
         end if;
      end loop;
   end Check_Name;

   procedure Make_Room (T : in out Table) is
   begin
      if T.Held = null then
         T.Held := new Symbol_Array (1 .. First_Size);
      elsif T.Used = T.Held'Last then
         declare
            Bigger : constant Symbol_Array_Access :=
              new Symbol_Array (1 .. 2 * T.Held'Last);
         begin
            Bigger (1 .. T.Used) := T.Held (1 .. T.Used);
            T.Held := Bigger;
         end;
      end if;
   end Make_Room;

   function Index_Of (T : Table; Name : Wide_Wide_String) return Natural is
      Looked_For : constant Wide_Wide_String := Resolved (Name);
   begin
      for I in 1 .. T.Used loop
         if T.Held (I).Name.all = Looked_For then
            return I;
         end if;
      end loop;
      return 0;
   end Index_Of;

   procedure Put (T     : in out Table;
                  Name  : Wide_Wide_String;
                  Value : Wide_Wide_String;
                  Pass  : Pass_Number)
   is
      Where : constant Natural := Index_Of (T, Name);
   begin
      if Where /= 0 then
         --  A symbol set again holds the new value, and the pass it was last
         --  set on: that is what a later pass reads.
         Free (T.Held (Where).Value);
         T.Held (Where).Value := new Wide_Wide_String'(Value);
         T.Held (Where).Pass := Pass;
         return;
      end if;

      Make_Room (T);
      T.Used := T.Used + 1;
      T.Held (T.Used) := (Name  => new Wide_Wide_String'(Resolved (Name)),
                          Value => new Wide_Wide_String'(Value),
                          Pass  => Pass);
   end Put;

   procedure Set (T     : in out Table;
                  Name  : Wide_Wide_String;
                  Value : Wide_Wide_String;
                  Pass  : Pass_Number := 1) is
   begin
      Check_Name (Name);
      if Is_System (Name) then
         Diagnostics.Fail
           (Reserved_Name'Identity,
            "a document cannot set """ & Shown (Name) &
            """: names beginning with $ are the processor's own system" &
            " symbols, and taking one would hide a character the formatter" &
            " supplies");
      end if;
      Put (T, Name, Value, Pass);
   end Set;

   procedure Set_System (T     : in out Table;
                         Name  : Wide_Wide_String;
                         Value : Wide_Wide_String) is
   begin
      Check_Name (Name);
      Put (T, Name, Value, 1);
   end Set_System;

   function Is_Set (T : Table; Name : Wide_Wide_String) return Boolean is
     (Index_Of (T, Name) /= 0);

   function Found (T : Table; Name : Wide_Wide_String; What : String)
      return Positive
   is
      Where : constant Natural := Index_Of (T, Name);
   begin
      if Where = 0 then
         Diagnostics.Fail
           (Undefined_Symbol'Identity,
            "no symbol """ & Shown (Resolved (Name)) & """ is set, so it has" &
            " no " & What);
      end if;
      return Where;
   end Found;

   function Value_Of (T : Table; Name : Wide_Wide_String)
      return Wide_Wide_String is
     (T.Held (Found (T, Name, "value")).Value.all);

   function Length_Of (T : Table; Name : Wide_Wide_String) return Natural is
     (T.Held (Found (T, Name, "length")).Value.all'Length);

   function Set_On (T : Table; Name : Wide_Wide_String) return Pass_Number is
     (T.Held (Found (T, Name, "pass")).Pass);

   function Count (T : Table) return Natural is (T.Used);

   procedure Start (T : in out Table) is

      procedure Character_Symbol (Name : Wide_Wide_String; Code : Natural) is
      begin
         Set_System (T, Name, [1 => Wide_Wide_Character'Val (Code)]);
      end Character_Symbol;

   begin
      T.Used := 0;

      --  The characters the processor supplies (document-processor.md section
      --  3.2). &$RB and &$FIGSP are the original's own; the rest are the
      --  characters that section adds, each named once, because a second name
      --  for one character is the second way to do one thing.
      Character_Symbol ("$RB", 16#00A0#);      --  required blank
      Character_Symbol ("$FIGSP", 16#2007#);   --  figure space
      Character_Symbol ("$WJ", 16#2060#);      --  word joiner
      Character_Symbol ("$ZWJ", 16#200D#);     --  zero width joiner
      Character_Symbol ("$ZWNJ", 16#200C#);    --  zero width non-joiner
      Character_Symbol ("$SHY", 16#00AD#);     --  soft hyphen
      Character_Symbol ("$NBHY", 16#2011#);    --  non-breaking hyphen
      Character_Symbol ("$RLM", 16#200F#);     --  right-to-left mark
      Character_Symbol ("$LRM", 16#200E#);     --  left-to-right mark
      Character_Symbol ("$NDASH", 16#2013#);
      Character_Symbol ("$MDASH", 16#2014#);
   end Start;

   function Character_Of_Code_Point (Text : Wide_Wide_String)
      return Wide_Wide_Character
   is
      --  "with or without a U+ prefix" (document-processor.md section 3.1).
      First : Natural := Text'First;
      Value : Natural := 0;

      procedure Reject (Why : String) is
      begin
         Diagnostics.Fail
           (Reference_Error'Identity,
            """" & Shown (Text) & """ is not a code point: " & Why);
      end Reject;

   begin
      if Text'Length >= 2
        and then Ada.Wide_Wide_Characters.Handling.To_Upper
                   (Text (Text'First)) = 'U'
        and then Text (Text'First + 1) = '+'
      then
         First := Text'First + 2;
      end if;

      if First > Text'Last then
         Reject ("there are no digits in it");
      end if;

      for I in First .. Text'Last loop
         declare
            C     : constant Wide_Wide_Character :=
              Ada.Wide_Wide_Characters.Handling.To_Upper (Text (I));
            Digit : Natural;
         begin
            if C in '0' .. '9' then
               Digit := Wide_Wide_Character'Pos (C) -
                        Wide_Wide_Character'Pos ('0');
            elsif C in 'A' .. 'F' then
               Digit := 10 + Wide_Wide_Character'Pos (C) -
                             Wide_Wide_Character'Pos ('A');
            else
               Reject ("it is written in hexadecimal, and this is not");
               Digit := 0;
            end if;

            --  Checked before multiplying, so that a long string of digits is
            --  refused as what it is rather than overflowing on the way.
            if Value > (16#10FFFF# - Digit) / 16 then
               Reject ("it is past U+10FFFF, the last code point");
            end if;
            Value := Value * 16 + Digit;
         end;
      end loop;

      if Value in 16#D800# .. 16#DFFF# then
         Reject ("a surrogate is not a character, and text holding one" &
                 " cannot be encoded");
      end if;

      return Wide_Wide_Character'Val (Value);
   end Character_Of_Code_Point;

   function Character_Of_Name (Name : Wide_Wide_String)
      return Wide_Wide_Character is
   begin
      Diagnostics.Fail
        (Reference_Error'Identity,
         "a character by its Unicode name (""" & Shown (Name) & """) needs" &
         " the character-name lookup, which is ICU4C's (framework.md section" &
         " 3.1) and is not bound yet; &$U'xxxx' takes a code point today");
      return ' ';
   end Character_Of_Name;

end Dcf_Symbols;
