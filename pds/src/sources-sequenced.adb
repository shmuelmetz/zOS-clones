--  Sources.Sequenced -- body. See sources-sequenced.ads.

package body Sources.Sequenced is

   procedure Check_Columns (First, Last : Column) is
   begin
      if Last < First then
         raise Constraint_Error with
           "the sequence field ends at column" & Column'Image (Last) &
           ", before it begins at column" & Column'Image (First);
      end if;
   end Check_Columns;

   function Open
     (Path  : String;
      First : Column := Default_First;
      Last  : Column := Default_Last) return Handle
   is
   begin
      Check_Columns (First, Last);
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
      Check_Columns (First, Last);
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

   --  Taking the number out of the columns, and out of the text, is shared
   --  with an ISPF-numbered member, so it lives in Sources.Line_Stores and
   --  the two cannot drift apart.
   overriding procedure Parse (S : in out Handle) is
   begin
      Streamed.Split_Numbered
        (S, Streamed.Bytes (S), S.From, S.To,
         Streamed.Path (Streamed.Base (S)));
   end Parse;

end Sources.Sequenced;
