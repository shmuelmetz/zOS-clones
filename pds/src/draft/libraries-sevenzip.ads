--  Libraries.Sevenzip -- a 7z archive.
--
--  DRAFT, 28 December 2026. Specification only; see draft/README.md.
--
--  WHAT THIS IS. One file holding entries compressed together in a solid
--  block, with a header describing the block and the entries in it. Reading
--  one member can mean decompressing everything up to it, which is the first
--  thing that sets this format apart from the others here: there is no
--  "stretch of octets" for a member to be read on its own.
--
--  STATISTICS: None, and no mapping is defined, because there is nowhere in
--  the format to put one (Shmuel, 28 December 2026: "others, e.g., directory,
--  7z, cannot"). The header records what the format's author chose to record
--  -- names, sizes, times, attributes -- and there is no per-entry field for
--  data of a vendor's own, so there is no honest place for the ISPF
--  statistics. A library copied into 7z loses them, and a copy utility says
--  so before it starts (pds/FORMATS.md 6).
--
--  A member's record format, record length and code page go the same way.
--
--  WHAT A CALLER CAN STILL DO. Read members, list them, and copy them where
--  only the octets matter. That is worth having: 7z is how a great deal of
--  material is actually passed around.
--
--  THE DECOMPRESSOR IS NOT WRITTEN HERE. As with zip, the body uses an
--  outside library, named in BUILD.md as a requirement of this class alone.
--  Until there is one, this class is a specification that says plainly what
--  the format cannot do, which is itself worth recording.
--
--  Written with LLM assistance from Claude (Opus 5) for the zOS-clones
--  project, 28 December 2026. An LLM is a tool, not an author.

with Libraries.Filed;

package Libraries.Sevenzip is

   type Handle (<>) is limited new Libraries.Filed.Base with private;

   function Open (Path : String) return Handle;

   overriding function Kind (A : Handle) return String;   --  "7z"
   overriding function Cannot_Represent (A : Handle) return String;
   overriding procedure Load (A : in out Handle);

   overriding function Content (A : Handle; Name : String) return String;

   --  None, All_Absent, and an empty mapping: the three inherited from
   --  Libraries.Filed.Base are already right, and they are named here so that
   --  a reader of this specification sees the answer without going up a
   --  level.
   overriding function Statistics_Held (A : Handle)
      return Statistics_Support;

   --  Whether reading this member means decompressing earlier ones, so that a
   --  caller listing a large archive is not surprised by what a single
   --  Content costs.
   function Solid (A : Handle) return Boolean;

private

   type Handle is limited new Libraries.Filed.Base with null record;

end Libraries.Sevenzip;
