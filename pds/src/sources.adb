--  Sources -- body. See sources.ads.

with Ada.Exceptions;

package body Sources is

   function Sort_Of (S : Source) return Source_Sort is (S.Sort);

   function Open
     (From : not null Concatenations.Chain_Access; Member : String)
      return Source
   is
      Part : constant Natural :=
        Concatenations.Part_Holding (From.all, Member);
   begin
      if Part = 0 then
         Ada.Exceptions.Raise_Exception
           (Libraries.Not_Found'Identity,
            "no part of this concatenation has a member named """ &
            Member & """");
      end if;
      declare
         --  The library the chain resolves to, descending through any nested
         --  concatenation: a member always lives in a library.
         Holder : constant Libraries.Library_Access :=
           Concatenations.Holding_Library (From.all, Member);
         Held   : constant String := Holder.Canonical_Name (Member);
      begin
         return S : Source (Member_Of_Concatenation, Held'Length) do
            S.Member := Held;
            S.Attr   := Holder.Attributes (Held);
            S.Held   := Holder;
            S.Part   := Part;
         end return;
      end;
   end Open;

   function Open (From : not null Streams.Stream_Access) return Source is
      Held : constant String := Streams.Name (From.all);
   begin
      return S : Source (A_Stream, Held'Length) do
         S.Member      := Held;
         S.Attr        := Streams.Attributes (From.all);
         S.Held_Stream := From;
      end return;
   end Open;

   function Name (S : Source) return String is (S.Member);

   function Held_In (S : Source) return String is
     (case S.Sort is
         when Member_Of_Concatenation => S.Held.Kind,
         when A_Stream                => Streams.Kind (S.Held_Stream.all));

   function Part_Number (S : Source) return Natural is
     (case S.Sort is
         when Member_Of_Concatenation => S.Part,
         when A_Stream                => 0);

   function Held_By (S : Source) return Libraries.Library_Access is
     (case S.Sort is
         when Member_Of_Concatenation => S.Held,
         when A_Stream                => null);

   function Cannot_Represent (S : Source) return String is
     (case S.Sort is
         when Member_Of_Concatenation => S.Held.Cannot_Represent,
         when A_Stream =>
           Streams.Cannot_Represent (S.Held_Stream.all));

   function Attributes (S : Source) return Members.Member_Attributes is
     (S.Attr);

   function Content (S : Source) return String is
     (case S.Sort is
         when Member_Of_Concatenation => S.Held.Content (S.Member),
         when A_Stream               => Streams.Content (S.Held_Stream.all));

   function Code_Page_Unknown (S : Source) return Boolean is
     (S.Attr.Page_Length = 0);

   function Code_Page (S : Source) return String is
     (if S.Attr.Page_Length = 0 then ""
      else S.Attr.Page (1 .. S.Attr.Page_Length));

end Sources;
