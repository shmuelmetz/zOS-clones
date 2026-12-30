--  Sources.Unsequenced -- a stream whose records carry no numbers: the
--  second of Shmuel's four kinds of source (sources.ads).
--
--  The plain sequential data set, and the commonest thing on the platforms
--  of framework.md 5.1: a text file. Its lines are its records, divided on
--  line ends, and it has no numbers at all -- Numbered is False and every
--  line's number is No_Number. A caller that wants numbers renumbers.
--
--  Written by Claude (Opus 5) for the zOS-clones project, 27 December 2026.

with Sources.Streamed;

with Members;

package Sources.Unsequenced is

   type Handle (<>) is limited new Streamed.Base with private;

   --  Open a file as an unsequenced stream. Raises
   --  Sources.Streamed.Not_A_Stream when the path is not an ordinary file.
   function Open (Path : String) return Handle;

   --  The same over a member's octets: a member read as records with no
   --  numbers. From names the library, for the diagnostics.
   function Open_Member
     (Name  : String;
      Octets : String;
      Attr  : Members.Member_Attributes;
      From  : String) return Handle;

   overriding function Kind (S : Handle) return String;
   overriding function Cannot_Represent (S : Handle) return String;
   overriding function Fractional_Numbers (S : Handle) return Boolean;
   overriding function Has_Sequence_Numbers (S : Handle) return Boolean;
   overriding procedure Parse (S : in out Handle);

private

   type Handle is limited new Streamed.Base with null record;

end Sources.Unsequenced;
