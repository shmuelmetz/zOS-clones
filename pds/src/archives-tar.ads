--  Archives.Tar -- the first concrete archive format.
--
--  tar was chosen first because every platform in framework.md 5.1 has it,
--  it stores members as they are, and its header is small enough to read
--  without a library. What it cannot hold is as interesting as what it can:
--  no ISPF statistics, no record format or length, and no code page, so an
--  archive of this kind tells a caller that through Cannot_Represent rather
--  than inventing values. GNU tar carries extended attributes only when asked
--  (--xattrs), and not in the fields this reads.
--
--  Written by Claude (Opus 5) for the zOS-clones project, 27 December 2026.

package Archives.Tar is

   type Handle (<>) is limited new Archive with private;

   --  Open a tar file and read its headers. Raises Sources.Malformed when a
   --  header is not a tar header or the file ends inside one, naming the
   --  offset.
   function Open (Path : String) return Handle;

   overriding function Kind (A : Handle) return String;
   overriding function Cannot_Represent (A : Handle) return String;
   overriding procedure Load (A : in out Handle);

private

   type Handle is limited new Archive with null record;

end Archives.Tar;
