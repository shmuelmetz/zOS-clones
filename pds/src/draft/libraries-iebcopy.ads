--  Libraries.IEBCOPY -- a data set unloaded by the original's own utility.
--
--  DRAFT, 28 December 2026. Specification only; see draft/README.md.
--
--  WHAT THIS IS. One file holding a partitioned data set as IEBCOPY unloaded
--  it: the data set's attributes, its directory entries as they stood, and the
--  members' records. It is the format a shop sends when it sends a library, so
--  it is the one that matters most for getting a real library in here, and it
--  is the only archive format in this project that was built to hold what a
--  PDS directory entry holds.
--
--  STATISTICS: Native, and not by a mapping of ours. The ISPF statistics sit
--  in each directory entry's user data, where ISPF wrote them; this class
--  reads that layout as it stands (pds/FORMATS.md 4.2) rather than
--  translating into a scheme of our own. Three consequences, written there
--  and repeated here because they bear on the code:
--
--    * the userid is in the host's code page and is converted through the
--      code page service, never copied octet for octet;
--    * the line counts are halfwords on the original, so a member with more
--      lines than a halfword holds arrived with a wrong count. It is reported
--      as it stands, and Statistics_Of_Format answers Narrowed for the three
--      counts, not Kept;
--    * the offsets and the packing of the dates are NOT in this project from
--      memory. They come from *z/OS ISPF Services Guide* and *z/OS DFSMSdfp
--      Utilities*, and until those are read this class is specification and
--      not code (framework.md 8.2).
--
--  WHAT IT CANNOT REPRESENT. Nothing of the directory. The data set's own
--  attributes (RECFM, LRECL, BLKSIZE) come through as the unload records
--  them, so a member read from here knows its record format, which a member
--  read from a tar does not.
--
--  WHERE IT SITS. A Libraries.Filed.Base, since the members are stretches of
--  octets inside one file and it allocates nothing of its own. Only Load,
--  Kind, Cannot_Represent and the three statistics functions are its own.
--
--  Written with LLM assistance from Claude (Opus 5) for the zOS-clones
--  project, 28 December 2026. An LLM is a tool, not an author.

with Libraries.Filed;

package Libraries.IEBCOPY is

   type Handle (<>) is limited new Libraries.Filed.Base with private;

   --  Open an unload and read its directory. Raises Malformed when a record
   --  is not one of the unload's own kinds or the file ends inside a member,
   --  naming the offset and what was expected there.
   function Open (Path : String) return Handle;

   overriding function Kind (A : Handle) return String;   --  "iebcopy"
   overriding function Cannot_Represent (A : Handle) return String;  --  ""
   overriding procedure Load (A : in out Handle);

   --  Native: the entry's user data, read as ISPF wrote it. The three line
   --  counts answer Narrowed, since the original stores each in a halfword.
   overriding function Statistics_Held (A : Handle)
      return Statistics_Support;
   overriding function Statistics_Of_Format (A : Handle)
      return Statistics_Fidelity;
   overriding function Statistics_Mapping (A : Handle) return String;

   --  The data set's own attributes, as the unload records them: what a
   --  caller needs to create a library of the same shape here.
   function Record_Format (A : Handle) return Members.Record_Format;
   function Record_Length (A : Handle) return Natural;
   function Block_Size (A : Handle) return Natural;

   --  Which code page the unload's own text is read in. An unload carries no
   --  statement of this, so it is given when the file is opened and defaults
   --  to nothing: the code page service has no default, by its own rule.
   function Host_Code_Page (A : Handle) return String;

private

   type Handle is limited new Libraries.Filed.Base with null record;

end Libraries.IEBCOPY;
