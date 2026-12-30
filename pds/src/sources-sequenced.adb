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

   function Open (Path       : String;
                  First      : Column;
                  Last       : Column;
                  Level_Last : Natural := 0) return Handle
   is
   begin
      Check_Columns (First, Last);
      return S : Handle do
         S.From     := First;
         S.To       := Last;
         S.Level_To := Level_Last;
         Streamed.Read_File (S, Path);
      end return;
   end Open;

   function Open_Member
     (Name       : String;
      Octets     : String;
      Attr       : Members.Member_Attributes;
      From       : String;
      First      : Column;
      Last       : Column;
      Level_Last : Natural := 0) return Handle
   is
   begin
      Check_Columns (First, Last);
      return S : Handle do
         S.From     := First;
         S.To       := Last;
         S.Level_To := Level_Last;
         Streamed.Read_Member (S, Name, Octets, Attr, From);
      end return;
   end Open_Member;

   overriding function Kind (S : Handle) return String is
     ("sequenced stream");

   overriding function Cannot_Represent (S : Handle) return String is
     ("fractional line numbers, statistics" &
      (if Code_Page_Unknown (S) then ", code pages" else ""));

   --  an ISPF sequence number is WHOLE: it is digits in columns of the
   --  record, and 100.000 would put a fraction on a number that cannot have
   --  one (Shmuel, 30 December 2026: "x,y is Wylbur; IPF uses integers").
   overriding function Fractional_Numbers (S : Handle) return Boolean
     is (False);

   overriding function Has_Sequence_Numbers (S : Handle) return Boolean is (True);

   function First_Column (S : Handle) return Column is (S.From);
   function Last_Column (S : Handle) return Column is (S.To);

   --  Taking the number out of the columns, and out of the text, is shared
   --  with an ISPF-numbered member, so it lives in Sources.Line_Stores and
   --  the two cannot drift apart.
   overriding procedure Parse (S : in out Handle) is
   begin
      Streamed.Split_Numbered
        (S, Streamed.Octets (S), S.From, S.To,
         Streamed.Path (Streamed.Base (S)), S.Level_To);
   end Parse;

end Sources.Sequenced;
