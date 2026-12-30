--  Sources.Member -- body. See sources-member.ads.

with Diagnostics;

package body Sources.Member is

   function Open
     (From : not null Concatenations.Chain_Access; Name : String)
      return Handle
   is
      Part : constant Natural := Concatenations.Part_Holding (From.all, Name);
   begin
      if Part = 0 then
         Diagnostics.Fail
           (Libraries.Not_Found'Identity,
            "no part of this concatenation has a member named """ &
            Name & """");
      end if;
      declare
         --  The library the chain resolves to, descending through any nested
         --  concatenation: a member always lives in a library.
         Holder : constant Libraries.Library_Access :=
           Concatenations.Holding_Library (From.all, Name);
         --  The library's own spelling, which the source carries from here
         --  on: the caller's spelling was only a key.
         Held   : constant String := Holder.Canonical_Name (Name);
      begin
         return S : Handle (Held'Length) do
            S.Member_Name := Held;
            S.Held        := Holder;
            S.Part        := Part;
            S.Attr        := Holder.Attributes (Held);
            Line_Stores.Split (S.Lines, Holder.Content (Held));
         end return;
      end;
   end Open;

   overriding function Kind (S : Handle) return String is
     ("concatenation member");

   overriding function Name (S : Handle) return String is (S.Member_Name);

   overriding function Cannot_Represent (S : Handle) return String is
     (S.Held.Cannot_Represent);

   overriding function Attributes (S : Handle)
      return Members.Member_Attributes is (S.Attr);

   overriding function Content (S : Handle) return String is
     (S.Held.Content (S.Member_Name));

   overriding function Line_Count (S : Handle) return Natural is
     (Line_Stores.Count (S.Lines));

   overriding function Line_Text (S : Handle; Index : Positive)
      return String is (Line_Stores.Text (S.Lines, Index));

   --  Until the record I/O service reads a sequenced member as such, a
   --  member carries no numbers of its own.
   --  a member read as a member keeps no numbers of its own, so the question
   --  does not arise; False is the form a whole-line scheme uses.
   overriding function Fractional_Numbers (S : Handle) return Boolean
     is (False);

   overriding function Has_Sequence_Numbers (S : Handle) return Boolean is (False);

   overriding function Sequence_Number_Of (S : Handle; Index : Positive)
      return Line_Number is (Line_Stores.Number (S.Lines, Index));

   --  A member read as a member keeps no numbers of its own, so it keeps no
   --  levels either: a level belongs to a sequence field, and this kind is
   --  where the octets came from rather than a numbering of them.
   overriding function Modification_Level_Of (S : Handle; Index : Positive)
      return Modification_Level is (Line_Stores.Level (S.Lines, Index));

   function Part_Number (S : Handle) return Positive is (S.Part);

   function Held_By (S : Handle) return Libraries.Library_Access is (S.Held);

end Sources.Member;
