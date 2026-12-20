-- Written by Claude (Opus 5.5): speed test, Ada version
with Ada.Text_IO; with Ada.Real_Time; use Ada.Real_Time;
procedure Example is
   type Byte is mod 256;
   subtype Column is Positive range 1 .. 80;
   type Card is array (Column) of Byte;
   type Deck is array (Positive range <>) of Card;
   type Bytes is array (Positive range <>) of Byte;
   type Table is array (Byte) of Byte;
   type Deck_Ptr is access Deck;
   D : constant Deck_Ptr := new Deck (1 .. 100_000);
   T : Table;
   S : constant Bytes := (33, 34, 35, 36, 37);
   Seed : Long_Long_Integer := 1;
   Hits : Natural := 0;
   Sum : Long_Long_Integer := 0;
   T0 : Time;

   function Find (D : Deck; S : Bytes; Lo, Hi : Column) return Natural with No_Inline, Convention => Ada;
   function Find (D : Deck; S : Bytes; Lo, Hi : Column) return Natural is
      N : Natural := 0;
   begin
      for R in D'Range loop
         Scan : for C in Lo .. Hi - S'Length + 1 loop
            for K in S'Range loop
               exit when D (R) (C + K - S'First) /= S (K);
               if K = S'Last then N := N + 1; exit Scan; end if;
            end loop;
         end loop Scan;
      end loop;
      return N;
   end Find;

   procedure Translate (D : in out Deck; T : Table) with No_Inline, Convention => Ada;
   procedure Translate (D : in out Deck; T : Table) is
   begin
      for R in D'Range loop
         for C in Column loop
            D (R) (C) := T (D (R) (C));
         end loop;
      end loop;
   end Translate;
begin
   for R in D'Range loop
      for C in Column loop
         Seed := (Seed * 1103515245 + 12345) mod 2147483648;
         D (R) (C) := Byte ((Seed / 65536) mod 64 + 1);
      end loop;
   end loop;
   for I in T'Range loop T (I) := I xor 1; end loop;
   for R in D'Range loop if R mod 7 = 0 then for K in S'Range loop D (R) (59 + K) := S (K); end loop; end if; end loop;
   T0 := Clock;
   for I in 1 .. 60 loop D (I) (80) := Byte (I); Hits := Hits + Find (D.all, S, 1, 72); end loop;
   Ada.Text_IO.Put_Line ("find" & Duration'Image (To_Duration (Clock - T0)) & Hits'Image);
   T0 := Clock;
   for I in 1 .. 60 loop Translate (D.all, T); end loop;
   Ada.Text_IO.Put_Line ("translate" & Duration'Image (To_Duration (Clock - T0)));
   for R in D'Range loop for C in Column loop Sum := Sum + Long_Long_Integer (D (R) (C)); end loop; end loop;
   Ada.Text_IO.Put_Line ("sum" & Sum'Image);
end Example;
