--  Dcf_Definitions -- body. See dcf_definitions.ads.

with Diagnostics;
with Ada.Unchecked_Deallocation;
with Ada.Wide_Wide_Characters.Handling;

package body Dcf_Definitions is

   First_Macros : constant := 32;
   First_Lines  : constant := 8;

   procedure Free is
     new Ada.Unchecked_Deallocation (Wide_Wide_String, Text_Access);
   procedure Free is
     new Ada.Unchecked_Deallocation (Line_Array, Line_Array_Access);

   --  A diagnostic is a String and a name is characters: a name past ASCII is
   --  shown by its code points, which is not the name but is nearer to it
   --  than octets would be. The same rule as Dcf_Symbols', and written here
   --  rather than shared, because a component that borrows another's private
   --  rendering acquires a dependency on it for no gain.
   function Shown (Text : Wide_Wide_String) return String is
      Digits_Of : constant String := "0123456789ABCDEF";
      Result    : String (1 .. 8 * Text'Length);
      At_Now    : Natural := 0;
      Plain     : Boolean := True;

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
            declare
               Of_It : constant String := Hex (Wide_Wide_Character'Pos (C));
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

   --  "is not case sensitive. That is, the macro name ABC is the same as the
   --  macro name abc" (macros.md section 2).
   function Folded (Name : Wide_Wide_String) return Wide_Wide_String is
     (Ada.Wide_Wide_Characters.Handling.To_Upper (Name));

   procedure Check_Name (Name : Wide_Wide_String) is
   begin
      if Name'Length = 0 then
         Diagnostics.Fail
           (Bad_Name'Identity, "a macro name cannot be empty");
      end if;
      if Name'Length > Name_Limit then
         Diagnostics.Fail
           (Bad_Name'Identity,
            "macro name """ & Shown (Name) & """ is" &
            Natural'Image (Name'Length) & " characters; a name holds at most" &
            Natural'Image (Name_Limit));
      end if;
      for C of Name loop
         if C = ' ' then
            Diagnostics.Fail
              (Bad_Name'Identity,
               "macro name """ & Shown (Name) & """ holds a blank; a name is" &
               " nonblank characters");
         end if;
      end loop;
   end Check_Name;

   function Index_Of (T : Table; Name : Wide_Wide_String) return Natural is
      Looked_For : constant Wide_Wide_String := Folded (Name);
   begin
      for I in 1 .. T.Used loop
         if T.Held (I).Name.all = Looked_For then
            return I;
         end if;
      end loop;
      return 0;
   end Index_Of;

   function Found (T : Table; Name : Wide_Wide_String; What : String)
      return Positive
   is
      Where : constant Natural := Index_Of (T, Name);
   begin
      if Where = 0 then
         Diagnostics.Fail
           (No_Such_Macro'Identity,
            "no macro """ & Shown (Folded (Name)) & """ is defined, so it has" &
            " no " & What);
      end if;
      return Where;
   end Found;

   --  The macro, made if it is not there yet.
   function Opened (T : in out Table; Name : Wide_Wide_String) return Positive
   is
      Where : Natural := Index_Of (T, Name);
   begin
      if Where /= 0 then
         return Where;
      end if;

      if T.Held = null then
         T.Held := new Macro_Array (1 .. First_Macros);
      elsif T.Used = T.Held'Last then
         declare
            Bigger : constant Macro_Array_Access :=
              new Macro_Array (1 .. 2 * T.Held'Last);
         begin
            Bigger (1 .. T.Used) := T.Held (1 .. T.Used);
            T.Held := Bigger;
         end;
      end if;

      T.Used := T.Used + 1;
      Where := T.Used;
      T.Held (Where) := (Name  => new Wide_Wide_String'(Folded (Name)),
                         Lines => new Line_Array (1 .. First_Lines),
                         Used  => 0);
      return Where;
   end Opened;

   procedure Make_Room (M : in out Macro) is
   begin
      if M.Used = M.Lines'Last then
         declare
            Bigger : constant Line_Array_Access :=
              new Line_Array (1 .. 2 * M.Lines'Last);
            Old    : Line_Array_Access := M.Lines;
         begin
            Bigger (1 .. M.Used) := M.Lines (1 .. M.Used);
            M.Lines := Bigger;
            Free (Old);
         end;
      end if;
   end Make_Room;

   procedure Start (T : in out Table) is
   begin
      T.Used := 0;
   end Start;

   procedure Define_Line (T    : in out Table;
                          Name : Wide_Wide_String;
                          At_Subscript : Subscript;
                          Text : Wide_Wide_String)
   is
      Where : Positive;
   begin
      Check_Name (Name);
      Where := Opened (T, Name);

      declare
         M  : Macro renames T.Held (Where);
         At_Now : Natural := 0;
      begin
         --  Held in subscript order, which is the order the lines run in.
         for I in 1 .. M.Used loop
            if M.Lines (I).At_Subscript = At_Subscript then
               --  A subscript already taken is replaced: that is how a
               --  document changes one line of a macro.
               Free (M.Lines (I).Text);
               M.Lines (I).Text := new Wide_Wide_String'(Text);
               return;
            elsif M.Lines (I).At_Subscript > At_Subscript then
               At_Now := I;
               exit;
            end if;
         end loop;

         Make_Room (M);
         if At_Now = 0 then
            At_Now := M.Used + 1;
         else
            M.Lines (At_Now + 1 .. M.Used + 1) := M.Lines (At_Now .. M.Used);
         end if;
         M.Lines (At_Now) := (At_Subscript => At_Subscript,
                              Text         => new Wide_Wide_String'(Text));
         M.Used := M.Used + 1;
      end;
   end Define_Line;

   procedure Add_Line (T    : in out Table;
                       Name : Wide_Wide_String;
                       Text : Wide_Wide_String)
   is
      Where : Positive;
      Next  : Subscript := Generated_Increment;
   begin
      Check_Name (Name);
      Where := Opened (T, Name);

      --  "an increment of 10, starting at 10", and past the highest the macro
      --  already holds, so that a generated line never replaces one.
      if T.Held (Where).Used > 0 then
         Next := T.Held (Where).Lines (T.Held (Where).Used).At_Subscript;
         Next := (Next / Generated_Increment + 1) * Generated_Increment;
      end if;

      Define_Line (T, Name, Next, Text);
   end Add_Line;

   procedure Clear (T : in out Table; Name : Wide_Wide_String) is
      Where : constant Natural := Index_Of (T, Name);
   begin
      if Where = 0 then
         return;
      end if;

      declare
         M : Macro renames T.Held (Where);
      begin
         for I in 1 .. M.Used loop
            Free (M.Lines (I).Text);
         end loop;
         M.Used := 0;
      end;
   end Clear;

   procedure Delete (T : in out Table; Name : Wide_Wide_String) is
      Where : constant Natural := Index_Of (T, Name);
   begin
      if Where = 0 then
         return;
      end if;

      Clear (T, Name);
      Free (T.Held (Where).Name);
      Free (T.Held (Where).Lines);

      --  The macros after it close up, so Count answers what is defined.
      T.Held (Where .. T.Used - 1) := T.Held (Where + 1 .. T.Used);
      T.Used := T.Used - 1;
   end Delete;

   procedure Delete_Line (T : in out Table;
                          Name : Wide_Wide_String;
                          At_Subscript : Subscript)
   is
      Where : constant Natural := Index_Of (T, Name);
   begin
      if Where = 0 then
         return;
      end if;

      declare
         M : Macro renames T.Held (Where);
      begin
         for I in 1 .. M.Used loop
            if M.Lines (I).At_Subscript = At_Subscript then
               Free (M.Lines (I).Text);
               M.Lines (I .. M.Used - 1) := M.Lines (I + 1 .. M.Used);
               M.Used := M.Used - 1;
               return;
            end if;
         end loop;
      end;
   end Delete_Line;

   function Is_Defined (T : Table; Name : Wide_Wide_String) return Boolean is
     (Index_Of (T, Name) /= 0);

   function Line_Count (T : Table; Name : Wide_Wide_String) return Natural is
     (T.Held (Found (T, Name, "lines")).Used);

   function At_Index (T : Table; Name : Wide_Wide_String; Index : Positive)
      return Macro_Line
   is
      Where : constant Positive := Found (T, Name, "lines");
   begin
      if Index > T.Held (Where).Used then
         Diagnostics.Fail
           (No_Such_Line'Identity,
            "macro """ & Shown (Folded (Name)) & """ holds" &
            Natural'Image (T.Held (Where).Used) & " lines; there is no line" &
            Positive'Image (Index));
      end if;
      return T.Held (Where).Lines (Index);
   end At_Index;

   function Line (T : Table; Name : Wide_Wide_String; Index : Positive)
      return Wide_Wide_String is
     (At_Index (T, Name, Index).Text.all);

   function Subscript_Of (T : Table; Name : Wide_Wide_String;
                          Index : Positive) return Subscript is
     (At_Index (T, Name, Index).At_Subscript);

   function Count (T : Table) return Natural is (T.Used);

end Dcf_Definitions;
