--  Archives -- body. See archives.ads.

with Ada.Streams.Stream_IO;
with Ada.Characters.Handling;
with Diagnostics;

package body Libraries.Filed is

   function Lower (S : String) return String
     renames Ada.Characters.Handling.To_Lower;

   function Find (A : Base'Class; Name : String) return Natural is
   begin
      for I in 1 .. A.Used loop
         if Lower (A.Entries (I).Name.all) = Lower (Name) then
            return I;
         end if;
      end loop;
      return 0;
   end Find;

   procedure Add
     (A      : in out Base'Class;
      Name   : String;
      Offset : Natural;
      Length : Natural;
      Attr   : Members.Member_Attributes)
   is
      Bigger : Entry_Array_Access;
   begin
      if A.Entries = null or else A.Used = A.Entries'Length then
         Bigger := new Entry_Array (1 .. Natural'Max (A.Used * 2, 16));
         if A.Entries /= null then
            Bigger (1 .. A.Used) := A.Entries (1 .. A.Used);
         end if;
         A.Entries := Bigger;
      end if;
      A.Used := A.Used + 1;
      A.Entries (A.Used) :=
        (Name   => new String'(Name),
         Offset => Offset,
         Length => Length,
         Attr   => Attr);
   end Add;

   procedure Set_File (A : in out Base'Class; Path : String) is
   begin
      A.File_Name := new String'(Path);
      A.Entries   := null;
      A.Used      := 0;
   end Set_File;

   function Entry_Count (A : Base'Class) return Natural is (A.Used);

   function Path (A : Base) return String is
     (if A.File_Name = null then "" else A.File_Name.all);

   overriding function Member_Count (A : Base) return Natural is (A.Used);

   overriding function Member_Name (A : Base; Index : Positive)
      return String is
   begin
      if Index > A.Used then
         Diagnostics.Fail
           (Not_Found'Identity,
            Path (A) & ": there is no member number" &
            Positive'Image (Index) & "; the archive holds" &
            Natural'Image (A.Used));
      end if;
      return A.Entries (Index).Name.all;
   end Member_Name;

   overriding function Has_Member (A : Base; Name : String)
      return Boolean is (Find (Base'Class (A), Name) /= 0);

   overriding function Canonical_Name (A : Base; Name : String)
      return String
   is
      I : constant Natural := Find (Base'Class (A), Name);
   begin
      if I = 0 then
         Diagnostics.Fail
           (Not_Found'Identity,
            Path (A) & " has no member named """ & Name & """");
      end if;
      return A.Entries (I).Name.all;
   end Canonical_Name;

   overriding function Attributes (A : Base; Name : String)
      return Members.Member_Attributes
   is
      I : constant Natural := Find (Base'Class (A), Name);
   begin
      if I = 0 then
         Diagnostics.Fail
           (Not_Found'Identity,
            Path (A) & " has no member named """ & Name & """");
      end if;
      return A.Entries (I).Attr;
   end Attributes;

   function Raw_Content (A : Base'Class; Index : Positive) return String is
      use Ada.Streams;
      File   : Stream_IO.File_Type;
      Length : constant Natural := A.Entries (Index).Length;
      Buffer : Stream_Element_Array (1 .. Stream_Element_Offset (Length));
      Last   : Stream_Element_Offset;
      Text   : String (1 .. Length);
   begin
      if Length = 0 then
         return "";
      end if;
      Stream_IO.Open (File, Stream_IO.In_File, Path (A));
      Stream_IO.Set_Index
        (File, Stream_IO.Positive_Count (A.Entries (Index).Offset + 1));
      Stream_IO.Read (File, Buffer, Last);
      Stream_IO.Close (File);
      if Natural (Last) < Length then
         Diagnostics.Fail
           (Malformed'Identity,
            Path (A) & ": member """ & A.Entries (Index).Name.all &
            """ says it is" & Natural'Image (Length) &
            " octets but the file ends after" & Stream_Element_Offset'Image (Last));
      end if;
      for I in 1 .. Length loop
         Text (I) := Character'Val (Buffer (Stream_Element_Offset (I)));
      end loop;
      return Text;
   exception
      when Malformed =>
         raise;
      when others =>
         if Stream_IO.Is_Open (File) then
            Stream_IO.Close (File);
         end if;
         raise;
   end Raw_Content;

   overriding function Content (A : Base; Name : String) return String is
      I : constant Natural := Find (Base'Class (A), Name);
   begin
      if I = 0 then
         Diagnostics.Fail
           (Not_Found'Identity,
            Path (A) & " has no member named """ & Name & """");
      end if;
      return Raw_Content (Base'Class (A), I);
   end Content;

   --  One refusal, for all three operations and every format that shares
   --  this body: what was asked, and the format that cannot do it.
   procedure Refuse (A : Base'Class; Asked : String; Name : String) is
   begin
      Diagnostics.Fail
        (Not_Writable'Identity,
         Asked & " " & Name & " in " & Path (A) & ": writing a " & A.Kind &
         " is not implemented here yet -- the format may well allow it, as" &
         " a zip allows adding and replacing members at the expense of" &
         " space. Copy the library into one that can be written, change it" &
         " there, and write the archive out with the program that makes" &
         " that format");
   end Refuse;

   overriding procedure Add_Member
     (A       : in out Base;
      Name    : String;
      Content : String;
      Attr    : Members.Member_Attributes) is
      pragma Unreferenced (Content, Attr);
   begin
      Refuse (Base'Class (A), "adding", Name);
   end Add_Member;

   overriding procedure Replace_Member
     (A       : in out Base;
      Name    : String;
      Content : String;
      Attr    : Members.Member_Attributes) is
      pragma Unreferenced (Content, Attr);
   begin
      Refuse (Base'Class (A), "replacing", Name);
   end Replace_Member;

   overriding procedure Delete_Member (A : in out Base; Name : String) is
   begin
      Refuse (Base'Class (A), "deleting", Name);
   end Delete_Member;

end Libraries.Filed;
