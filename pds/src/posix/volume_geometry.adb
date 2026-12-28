--  Volume_Geometry -- POSIX body. See the specification for what this is.
--
--  statvfs answers f_frsize, the fundamental block size of the file system,
--  which is its unit of allocation and so the cluster here. The sector is the
--  512 octets POSIX fixes for st_blocks: "the number of blocks allocated for
--  this object ... in 512-byte units" is the one unit the standard names, so
--  it is the one this package reports rather than a guess at the medium.
--  Where a caller needs the device's own sector, Linux has BLKSSZGET and the
--  BSDs DIOCGSECTORSIZE, both of which need a device rather than a path and
--  a privilege a user program may not have; that is a port's business, not
--  this layer's.
--
--  The two fields are read by offset, which is a layout assumption and is
--  therefore checked rather than trusted. Verified on openSUSE Leap 16.1
--  under WSL, 28 December 2026, with a C program using offsetof: unsigned
--  long is 8 octets, f_bsize sits at 0 and f_frsize at 8, the structure is
--  112 octets, and /tmp reports 4096 for both. The Ada here is NOT compiled
--  on that system -- GNAT is not installed there and installing it wants a
--  password that is his to type -- so what is verified is the layout, which
--  was the risk; the code itself awaits a build on a POSIX system.
--
--  Because it is an assumption, Of_Path refuses a figure that cannot be a
--  file system's allocation unit rather than passing it on: a wrong offset
--  shows up as a number that is not a power of two in the range a file
--  system uses, and a refusal naming the figure tells whoever ports this
--  exactly what to look at. A silently wrong cluster size would charge every
--  member wrongly, which is the fault this package was written to end.
--
--  Written by Claude (Opus 5) for the zOS-clones project, 28 December 2026.

with Interfaces.C;
with Interfaces.C.Strings;
with Ada.Directories;
with Diagnostics;

package body Volume_Geometry is

   POSIX_Block : constant := 512;

   --  Bigger than any allocation unit a file system uses, and small enough
   --  that a word read from the wrong offset is unlikely to pass for one.
   Largest_Cluster : constant := 2 ** 20;

   function Is_Power_Of_Two (N : Positive) return Boolean is
      Value : Positive := N;
   begin
      while Value > 1 loop
         if Value mod 2 /= 0 then
            return False;
         end if;
         Value := Value / 2;
      end loop;
      return True;
   end Is_Power_Of_Two;

   --  Only the two fields this package reads are named; the rest of the
   --  structure is carried as filler, since its size differs by system and
   --  the call writes into it.
   type Statvfs_Buffer is array (1 .. 256) of Interfaces.C.unsigned_char;

   function C_Statvfs
     (Path : Interfaces.C.Strings.chars_ptr;
      Buf  : access Statvfs_Buffer) return Interfaces.C.int
   with Import, Convention => C, External_Name => "statvfs";

   --  f_bsize then f_frsize, each an unsigned long at the front of the
   --  structure on the systems this builds for.
   function Word_At (Buf : Statvfs_Buffer; Index : Positive) return Natural is
      Value : Natural := 0;
      Size  : constant := Interfaces.C.unsigned_long'Size / 8;
      First : constant Positive := (Index - 1) * Size + 1;
   begin
      for I in reverse 0 .. Size - 1 loop
         Value := Value * 256 + Natural (Buf (First + I));
      end loop;
      return Value;
   end Word_At;

   function Of_Path (Path : String) return Units is
      Full : constant String := Ada.Directories.Full_Name (Path);
      Buf  : aliased Statvfs_Buffer := (others => 0);
      Name : Interfaces.C.Strings.chars_ptr :=
        Interfaces.C.Strings.New_String (Full);
      Ok   : Interfaces.C.int;
      Frag : Natural;
   begin
      Ok := C_Statvfs (Name, Buf'Access);
      Interfaces.C.Strings.Free (Name);
      if Integer (Ok) /= 0 then
         Diagnostics.Fail
           (Unknown'Identity,
            "statvfs could not read the file system holding " & Full);
      end if;
      --  f_frsize is the second word; a system that leaves it 0 means
      --  f_bsize, the first.
      Frag := Word_At (Buf, 2);
      if Frag = 0 then
         Frag := Word_At (Buf, 1);
      end if;
      if Frag = 0 or else Frag mod POSIX_Block /= 0
        or else Frag > Largest_Cluster
        or else not Is_Power_Of_Two (Frag)
      then
         Diagnostics.Fail
           (Unknown'Identity,
            "statvfs on " & Full & " answered with a block size of" &
            Natural'Image (Frag) & ", which no file system allocates in: it" &
            " must be a power of two, a multiple of the" &
            Natural'Image (POSIX_Block) & " octets POSIX counts allocation" &
            " in, and no larger than" & Natural'Image (Largest_Cluster) &
            ". Either this system's struct statvfs is laid out differently" &
            " from the offsets this body reads (f_bsize at 0, f_frsize at" &
            " one word) or the call wrote nothing");
      end if;
      return (Sector_Octets  => POSIX_Block,
              Cluster_Octets => Frag);
   end Of_Path;

end Volume_Geometry;
