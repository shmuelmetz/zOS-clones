--  Sources.Streamed -- body. See sources-streamed.ads.

with Ada.Strings.Unbounded;
with Ada.Directories;
with Ada.Streams.Stream_IO;
with Diagnostics;
with File_Attributes;

package body Sources.Streamed is

   use type Ada.Directories.File_Kind;

   --  The whole file, as octets, one Character to a octet: a stream may be in
   --  any code page, so nothing here reads it as text.
   --  Every octet of the file, read in chunks until it ends.
   --
   --  Not sized from Stream_IO.Size: a device or a pipe answers 0 or a
   --  figure that means nothing, so a size-shaped read returned nothing for
   --  "pdsutil --lines /dev/stdin" while reporting success. Reading until
   --  the end works for both, and for an ordinary file it reads the same
   --  octets as before (Shmuel, 28 December 2026: "For text file, special
   --  case nul, stream, tmp?" -- the answer is that a stream is read as a
   --  stream, with no case for any of the three).
   Chunk_Octets : constant := 64 * 1024;

   function Read_Whole (Path : String) return String is
      use Ada.Streams;
      use Ada.Strings.Unbounded;
      File   : Stream_IO.File_Type;
      Whole  : Unbounded_String;
      Buffer : Stream_Element_Array (1 .. Chunk_Octets);
      Last   : Stream_Element_Offset;
   begin
      Stream_IO.Open (File, Stream_IO.In_File, Path);
      loop
         Stream_IO.Read (File, Buffer, Last);
         exit when Last < Buffer'First;
         declare
            Text : String (1 .. Natural (Last));
         begin
            for I in Text'Range loop
               Text (I) := Character'Val (Buffer (Stream_Element_Offset (I)));
            end loop;
            Append (Whole, Text);
         end;
         exit when Last < Buffer'Last;
      end loop;
      Stream_IO.Close (File);
      return To_String (Whole);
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
         Diagnostics.Fail
           (Not_A_Stream'Identity, Path & " does not exist");
      elsif Ada.Directories.Kind (Path) not in Ada.Directories.Ordinary_File
                                          | Ada.Directories.Special_File
      then
         Diagnostics.Fail
           (Not_A_Stream'Identity,
            Path & " is a " &
            Ada.Directories.File_Kind'Image (Ada.Directories.Kind (Path)) &
            ", which holds no octets to read: a stream is an ordinary file," &
            " a device or a pipe");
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
           File_Attributes.Read_Code_Page (Path);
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

   overriding function Modification_Level_Of (S : Base; Index : Positive)
      return Modification_Level is (Line_Stores.Level (S.Store, Index));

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
     (S          : in out Base'Class;
      Text       : String;
      First      : Positive;
      Last       : Positive;
      From       : String;
      Level_Last : Natural := 0) is
   begin
      Line_Stores.Split_Numbered
        (S.Store, Text, First, Last, From, Level_Last);
   end Split_Numbered;

end Sources.Streamed;
