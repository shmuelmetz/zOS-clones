--  Sources.Unsequenced -- body. See sources-unsequenced.ads.

package body Sources.Unsequenced is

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

   overriding function Kind (S : Handle) return String is
     ("unsequenced stream");

   overriding function Cannot_Represent (S : Handle) return String is
     ("line numbers, statistics, record format and length" &
      (if Code_Page_Unknown (S) then ", code pages" else ""));

   --  an unsequenced stream has no numbers at all; six is what a listing
   --  pads with.
   overriding function Number_Width (S : Handle) return Positive
     is (6);

   overriding function Has_Sequence_Numbers (S : Handle) return Boolean is (False);

   overriding procedure Parse (S : in out Handle) is
   begin
      --  Nothing to take out and nothing to number: the lines are the
      --  records as they stand.
      Streamed.Split_Lines (S, Streamed.Octets (S));
   end Parse;

end Sources.Unsequenced;
