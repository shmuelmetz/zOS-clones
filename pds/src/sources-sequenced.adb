--  Sources.Sequenced -- body. See sources-sequenced.ads.

with Ada.Exceptions;
with Ada.Characters.Handling;
with Sources.Line_Stores;

package body Sources.Sequenced is

   function Open
     (Path  : String;
      First : Column := Default_First;
      Last  : Column := Default_Last) return Handle
   is
   begin
      if Last < First then
         raise Constraint_Error with
           "the sequence field ends at column" & Column'Image (Last) &
           ", before it begins at column" & Column'Image (First);
      end if;
      return S : Handle do
         S.From := First;
         S.To   := Last;
         Streamed.Read_File (S, Path);
      end return;
   end Open;

   function Open_Member
     (Name  : String;
      Bytes : String;
      Attr  : Members.Member_Attributes;
      From  : String;
      First : Column := Default_First;
      Last  : Column := Default_Last) return Handle
   is
   begin
      if Last < First then
         raise Constraint_Error with
           "the sequence field ends at column" & Column'Image (Last) &
           ", before it begins at column" & Column'Image (First);
      end if;
      return S : Handle do
         S.From := First;
         S.To   := Last;
         Streamed.Read_Member (S, Name, Bytes, Attr, From);
      end return;
   end Open_Member;

   overriding function Kind (S : Handle) return String is
     ("sequenced stream");

   overriding function Cannot_Represent (S : Handle) return String is
     ("fractional line numbers, statistics" &
      (if Code_Page_Unknown (S) then ", code pages" else ""));

   overriding function Numbered (S : Handle) return Boolean is (True);

   function First_Column (S : Handle) return Column is (S.From);
   function Last_Column (S : Handle) return Column is (S.To);

   overriding procedure Parse (S : in out Handle) is
      --  The records first, then the field out of each: splitting is the
      --  same work for every stream kind, and lives in one place.
      Records : Line_Stores.Store;
   begin
      Line_Stores.Split (Records, Streamed.Bytes (S));

      for I in 1 .. Line_Stores.Count (Records) loop
         declare
            Whole : constant String := Line_Stores.Text (Records, I);
            --  A record shorter than the field carries no number: the last
            --  record of a file is often short, and that is not an error.
            Has   : constant Boolean := Whole'Length >= S.To;
            Field : constant String :=
              (if Has
               then Whole (Whole'First + S.From - 1 .. Whole'First + S.To - 1)
               else "");
            Blank : Boolean := True;
            Num   : Line_Number := No_Number;
         begin
            if Has then
               for C of Field loop
                  if C /= ' ' then
                     Blank := False;
                  end if;
                  if not Blank
                    and then not Ada.Characters.Handling.Is_Digit (C)
                    and then C /= ' '
                  then
                     Ada.Exceptions.Raise_Exception
                       (Malformed'Identity,
                        "line" & Positive'Image (I) & " of " &
                        Streamed.Path (Streamed.Base (S)) & " has """ & Field &
                        """ in columns" & Column'Image (S.From) & " to" &
                        Column'Image (S.To) & ", which is not a sequence" &
                        " number");
                  end if;
               end loop;

               if not Blank then
                  --  A sequence number is whole, so it is thousandths with
                  --  no fraction: 12 is 12_000, beside WYLBUR's 12.345.
                  declare
                     Trimmed : String (1 .. Field'Length);
                     Len     : Natural := 0;
                  begin
                     for C of Field loop
                        if C /= ' ' then
                           Len := Len + 1;
                           Trimmed (Len) := C;
                        end if;
                     end loop;
                     Num := Line_Number'Value (Trimmed (1 .. Len)) * 1000;
                  end;
               end if;

               --  The text is the record without its number: numbering is
               --  the source's business, not the line's.
               Streamed.Add_Line
                 (S, Whole (Whole'First .. Whole'First + S.From - 2), Num);
            else
               Streamed.Add_Line (S, Whole, No_Number);
            end if;
         end;
      end loop;
   end Parse;

end Sources.Sequenced;
