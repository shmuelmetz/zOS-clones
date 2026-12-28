--  Sources.Streamed -- body. See sources-streamed.ads.

with Ada.Directories;
with Ada.Streams.Stream_IO;
with Ada.Exceptions;
with File_Attributes;

package body Sources.Streamed is

   use type Ada.Directories.File_Kind;

   --  The whole file, as octets, one Character to a octet: a stream may be in
   --  any code page, so nothing here reads it as text.
   function Read_Whole (Path : String) return String is
      use Ada.Streams;
      File : Stream_IO.File_Type;
   begin
      Stream_IO.Open (File, Stream_IO.In_File, Path);
      declare
         Length : constant Natural := Natural (Stream_IO.Size (File));
         Buffer : Stream_Element_Array (1 .. Stream_Element_Offset (Length));
         Last   : Stream_Element_Offset;
         Text   : String (1 .. Length);
      begin
         if Length = 0 then
            Stream_IO.Close (File);
            return "";
         end if;
         Stream_IO.Read (File, Buffer, Last);
         Stream_IO.Close (File);
         for I in 1 .. Natural (Last) loop
            Text (I) := Character'Val (Buffer (Stream_Element_Offset (I)));
         end loop;
         return Text (1 .. Natural (Last));
      end;
   exception
      when others =>
         if Stream_IO.Is_Open (File) then
            Stream_IO.Close (File);
         end if;
         raise;
   end Read_Whole;

   procedure Read_File (S : in out Base'Class; Path : String) is
   begin
      if not Ada.Directories.Exists (Path) then
         Ada.Exceptions.Raise_Exception
           (Not_A_Stream'Identity, Path & " does not exist");
      elsif Ada.Directories.Kind (Path) /= Ada.Directories.Ordinary_File then
         Ada.Exceptions.Raise_Exception
           (Not_A_Stream'Identity,
            Path & " is a " &
            Ada.Directories.File_Kind'Image (Ada.Directories.Kind (Path)) &
            ", not an ordinary file");
      end if;

      S.File_Path := new String'(Path);
      S.Base_Name := new String'(Ada.Directories.Simple_Name (Path));
      S.Data      := new String'(Read_Whole (Path));
      S.Attr      := Members.No_Attributes;
      S.Attr.Octet_Length := S.Data'Length;

      --  Whatever the stream itself knows: its code page, where the file
      --  system carries the attribute. No test for support first -- an
      --  absent attribute and a file system that holds none answer alike.
      declare
         Page : constant String :=
           File_Attributes.Read (Path, File_Attributes.Code_Page_Attribute);
      begin
         if Page'Length > 0 and then Page'Length <= S.Attr.Page'Length then
            S.Attr.Page (1 .. Page'Length) := Page;
            S.Attr.Page_Length := Page'Length;
            S.Attr.Page_Origin := Members.From_Attribute;
            S.Attr.Attribute_Page (1 .. Page'Length) := Page;
            S.Attr.Attribute_Length := Page'Length;
         end if;
      exception
         when File_Attributes.Attribute_Error =>
            S.Attr.Page_Disagrees := True;      --  there, and unreadable
      end;

      Parse (S);
   end Read_File;

   procedure Read_Member
     (S     : in out Base'Class;
      Name  : String;
      Octets : String;
      Attr  : Members.Member_Attributes;
      From  : String)
   is
   begin
      S.File_Path := new String'("member " & Name & " of " & From);
      S.Base_Name := new String'(Name);
      S.Data      := new String'(Octets);
      S.Attr      := Attr;
      --  The library knows the length; where it does not, the octets do.
      if S.Attr.Octet_Length = 0 then
         S.Attr.Octet_Length := Octets'Length;
      end if;
      Parse (S);
   end Read_Member;

   overriding function Name (S : Base) return String is (S.Base_Name.all);

   overriding function Attributes (S : Base)
      return Members.Member_Attributes is (S.Attr);

   overriding function Content (S : Base) return String is (S.Data.all);

   overriding function Line_Count (S : Base) return Natural is
     (Line_Stores.Count (S.Store));

   overriding function Line_Text (S : Base; Index : Positive)
      return String is (Line_Stores.Text (S.Store, Index));

   overriding function Sequence_Number_Of (S : Base; Index : Positive)
      return Line_Number is (Line_Stores.Number (S.Store, Index));

   function Path (S : Base) return String is (S.File_Path.all);

   function Octets (S : Base'Class) return String is (S.Data.all);

   procedure Add_Line (S : in out Base'Class; Text : String;
                       Number : Line_Number := No_Number) is
   begin
      Line_Stores.Add (S.Store, Text, Number);
   end Add_Line;

   procedure Split_Lines (S : in out Base'Class; Text : String) is
   begin
      Line_Stores.Split (S.Store, Text);
   end Split_Lines;

   procedure Split_Numbered
     (S     : in out Base'Class;
      Text  : String;
      First : Positive;
      Last  : Positive;
      From  : String) is
   begin
      Line_Stores.Split_Numbered (S.Store, Text, First, Last, From);
   end Split_Numbered;

end Sources.Streamed;
