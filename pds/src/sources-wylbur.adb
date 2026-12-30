--  Sources.Wylbur -- body. See sources-wylbur.ads.

with Diagnostics;

package body Sources.Wylbur is

   EBCDIC_Blank : constant Character := Character'Val (16#40#);

   --  A raw number as the format stores it, before the form is settled.
   type Raw_Number is mod 2 ** 32;

   type Raw_Array is array (Positive range <>) of Raw_Number;
   type Raw_Array_Access is access Raw_Array;

   type Text_Access is access String;
   type Text_Array is array (Positive range <>) of Text_Access;
   type Text_Array_Access is access Text_Array;

   function Open (Path : String) return Handle is
   begin
      return S : Handle do
         Streamed.Read_File (S, Path);
      end return;
   end Open;

   function Open_Member
     (Name  : String;
      Octets : String;
      Attr  : Members.Member_Attributes;
      From  : String) return Handle
   is
   begin
      return S : Handle do
         Streamed.Read_Member (S, Name, Octets, Attr, From);
      end return;
   end Open_Member;

   overriding function Kind (S : Handle) return String is ("wylbur stream");

   --  Nothing is lost: the format carries the numbers it was made for, and
   --  the code page is the attribute's business.
   overriding function Cannot_Represent (S : Handle) return String is
     ("statistics" & (if Code_Page_Unknown (S) then ", code pages" else ""));

   --  eight, the width of iiii.fff, because WYLBUR's numbers are fractional.
   overriding function Number_Width (S : Handle) return Positive
     is (8);

   overriding function Has_Sequence_Numbers (S : Handle) return Boolean is (True);

   function Form (S : Handle) return Number_Form is (S.Numbers);

   function Nih (S : Handle) return Boolean is (S.Is_Nih);

   overriding procedure Parse (S : in out Handle) is
      Data  : constant String := Streamed.Octets (S);
      Where : Natural := Data'First;

      --  Grown as the blocks are read; a stream is parsed once.
      Raws  : Raw_Array_Access := new Raw_Array (1 .. 256);
      Texts : Text_Array_Access := new Text_Array (1 .. 256);
      Count : Natural := 0;

      function Octet (At_Index : Natural) return Natural is
        (Character'Pos (Data (At_Index)));

      function Halfword (At_Index : Natural) return Natural is
        (Octet (At_Index) * 256 + Octet (At_Index + 1));

      procedure Wrong (Why : String; At_Index : Natural) is
      begin
         Diagnostics.Fail
           (Malformed'Identity,
            Streamed.Path (Streamed.Base (S)) & " is not WYLBUR edit format: " & Why &
            " at offset" & Natural'Image (At_Index - Data'First));
      end Wrong;

      procedure Remember (Number : Raw_Number; Text : String) is
      begin
         if Count = Raws'Last then
            declare
               More_Raws  : constant Raw_Array_Access :=
                 new Raw_Array (1 .. 2 * Raws'Last);
               More_Texts : constant Text_Array_Access :=
                 new Text_Array (1 .. 2 * Texts'Last);
            begin
               More_Raws (1 .. Count) := Raws (1 .. Count);
               More_Texts (1 .. Count) := Texts (1 .. Count);
               Raws := More_Raws;
               Texts := More_Texts;
            end;
         end if;
         Count := Count + 1;
         Raws (Count) := Number;
         Texts (Count) := new String'(Text);
      end Remember;

   begin
      while Where <= Data'Last loop
         if Where + 1 > Data'Last then
            Wrong ("a block without its used count", Where);
         end if;

         declare
            Raw_Used : constant Natural := Halfword (Where);
            Nih_Here : constant Boolean := Raw_Used >= 16#8000#;
            Used     : constant Natural := Raw_Used mod 16#8000#;
            Stop     : Natural;
            At_Line  : Natural := Where + 2;
         begin
            if Used < 2 or else Where + Used - 1 > Data'Last then
               Wrong ("a used count of" & Natural'Image (Used) &
                      " that does not fit the file", Where);
            end if;
            if Nih_Here then
               S.Is_Nih := True;
            end if;
            Stop := Where + Used - 1;

            while At_Line <= Stop loop
               if At_Line + 4 > Stop then
                  Wrong ("a line header that runs past its block", At_Line);
               end if;

               declare
                  Flags  : constant Natural :=
                    (if Nih_Here then Octet (At_Line) else 0);
                  --  In NIH format the number's top octet carries flags, so
                  --  only its low three bits belong to the number.
                  Top    : constant Natural :=
                    (if Nih_Here then Octet (At_Line) mod 8
                     else Octet (At_Line));
                  Number : constant Raw_Number :=
                    Raw_Number (Top) * 2 ** 24 +
                    Raw_Number (Octet (At_Line + 1)) * 2 ** 16 +
                    Raw_Number (Octet (At_Line + 2)) * 256 +
                    Raw_Number (Octet (At_Line + 3));
                  Long   : constant Boolean :=
                    Nih_Here and then (Flags / 8) mod 2 = 1;   --  X'08'
                  Plain  : constant Boolean :=
                    Nih_Here and then (Flags / 16) mod 2 = 1;  --  X'10'
                  Length : Natural;
                  At_Text : Natural;
               begin
                  if Long then
                     if At_Line + 5 > Stop then
                        Wrong ("a two-octet length that runs past its block",
                               At_Line);
                     end if;
                     Length := Halfword (At_Line + 4);
                     At_Text := At_Line + 6;
                  else
                     Length := Octet (At_Line + 4);
                     At_Text := At_Line + 5;
                  end if;

                  if At_Text + Length - 1 > Stop then
                     Wrong ("a line of" & Natural'Image (Length) &
                            " octets that runs past its block", At_Line);
                  end if;

                  declare
                     Stored : constant String :=
                       Data (At_Text .. At_Text + Length - 1);
                  begin
                     if Plain then
                        Remember (Number, Stored);      --  stored raw
                     else
                        --  Groups of bbbbnnnn: b blanks, then n octets.
                        declare
                           Line : String (1 .. 32_767);
                           Len  : Natural := 0;
                           Q    : Natural := Stored'First;
                        begin
                           while Q <= Stored'Last loop
                              declare
                                 Group  : constant Natural :=
                                   Character'Pos (Stored (Q));
                                 Blanks : constant Natural := Group / 16;
                                 Octets  : constant Natural := Group mod 16;
                              begin
                                 if Q + Octets > Stored'Last then
                                    Wrong ("a compression group that does" &
                                           " not close", At_Text);
                                 end if;
                                 for I in 1 .. Blanks loop
                                    Len := Len + 1;
                                    Line (Len) := EBCDIC_Blank;
                                 end loop;
                                 for I in 1 .. Octets loop
                                    Len := Len + 1;
                                    Line (Len) := Stored (Q + I);
                                 end loop;
                                 Q := Q + 1 + Octets;
                              end;
                           end loop;
                           Remember (Number, Line (1 .. Len));
                        end;
                     end if;
                  end;

                  At_Line := At_Text + Length;
               end;
            end loop;

            Where := Where + Used;
         end;
      end loop;

      --  The number form is a property of the stream, not of a line: read
      --  as halfword pairs only when every number could be one and at least
      --  one has a whole part, as wylbur.py's form() has it.
      declare
         Pairs : Boolean := Count > 0;
         Any   : Boolean := False;
      begin
         for I in 1 .. Count loop
            if (Raws (I) mod 2 ** 16) >= 1000
              or else (Raws (I) / 2 ** 16) > 9999
            then
               Pairs := False;
            end if;
            if (Raws (I) / 2 ** 16) > 0 then
               Any := True;
            end if;
         end loop;
         S.Numbers := (if Pairs and Any then Halfword_Pair else Fullword);
      end;

      for I in 1 .. Count loop
         declare
            --  WYLBUR's numbers are the FRACTIONAL ones, and the
            --  constructor says which scheme this is: a halfword pair is
            --  the whole part and the thousandths, a fullword is
            --  thousandths outright.
            N : constant Line_Number :=
              (if S.Numbers = Halfword_Pair
               then Fraction (Thousandths (Raws (I) / 2 ** 16) * 1000 +
                              Thousandths (Raws (I) mod 2 ** 16))
               else Fraction (Thousandths (Raws (I))));
         begin
            Streamed.Add_Line (S, Texts (I).all, N);
         end;
      end loop;
   end Parse;

end Sources.Wylbur;
