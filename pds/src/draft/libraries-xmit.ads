--  Libraries.XMIT -- a file written by TSO TRANSMIT.
--
--  DRAFT, 28 December 2026. Specification only; see draft/README.md.
--
--  WHAT THIS IS. The form a data set takes when it is mailed from a mainframe:
--  control records naming the sender, the receiver and the data set, wrapped
--  around what is, for a partitioned data set, an IEBCOPY unload. So this
--  class is a thin one. It reads the control records for what they say about
--  the data set, finds the unload inside, and from there the work is
--  Libraries.IEBCOPY's.
--
--  STATISTICS: Native, through the unload. There is no statistics mapping of
--  XMIT's own: the statistics are in the unload's directory entries, as
--  pds/FORMATS.md 4.2 says, and this class answers with that mapping rather
--  than inventing a second one.
--
--  A sequential data set may also be transmitted, and then there is no unload
--  and no directory: the file is one member, named by the data set. Such a
--  file reports one member and None for statistics, because there is no
--  directory entry anywhere in it to hold one.
--
--  WHAT IS DELIBERATELY NOT READ. Who sent it, to whom, and when: the control
--  records carry a userid and a node, which is personal data of somebody's,
--  and this project has no use for it. The data set name is read, since it
--  names the library.
--
--  Written with LLM assistance from Claude (Opus 5) for the zOS-clones
--  project, 28 December 2026. An LLM is a tool, not an author.

with Libraries.Filed;

package Libraries.XMIT is

   type Handle (<>) is limited new Libraries.Filed.Base with private;

   --  Raises Malformed when the control records are not TRANSMIT's, naming
   --  the offset, and Not_A_Library when what is inside is neither an unload
   --  nor a sequential data set.
   function Open (Path : String) return Handle;

   overriding function Kind (A : Handle) return String;   --  "xmit"
   overriding function Cannot_Represent (A : Handle) return String;
   overriding procedure Load (A : in out Handle);

   --  Native where the file holds an unload, None where it holds a sequential
   --  data set: the answer depends on what is inside, so it is a function of
   --  the handle and not of the format.
   overriding function Statistics_Held (A : Handle)
      return Statistics_Support;
   overriding function Statistics_Of_Format (A : Handle)
      return Statistics_Fidelity;
   overriding function Statistics_Mapping (A : Handle) return String;

   --  The data set name the control records carry, for a diagnostic and for
   --  naming the one member of a transmitted sequential data set.
   function Data_Set_Name (A : Handle) return String;

   --  True where the file holds a partitioned data set's unload, False where
   --  it holds a sequential data set.
   function Holds_A_Library (A : Handle) return Boolean;

private

   type Handle is limited new Libraries.Filed.Base with null record;

end Libraries.XMIT;
