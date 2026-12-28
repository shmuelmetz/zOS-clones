--  Members -- what is known about a member, whatever holds it.
--
--  Split out of Libraries on 27 December 2026 so that a directory library, an
--  archive of any format and a concatenation of them can all speak of a
--  member in the same terms (framework.md 4.1).
--
--  A field that is not known is not zero: a member may have no statistics at
--  all, and a statistic no editor of ours can maintain stays unknown rather
--  than being invented.
--
--  Written by Claude (Opus 5) for the zOS-clones project.

with Ada.Calendar;

package Members is

   type Count is new Natural;
   Unknown_Count : constant Count := Count'Last;

   --  Stands in for a date that was never recorded. Nothing prints it: the
   --  Has_ flags decide whether there is a date at all.
   No_Date : constant Ada.Calendar.Time :=
     Ada.Calendar.Time_Of (1901, 1, 1, 0.0);

   type Statistics is record
      Version, Modification : Count   := Unknown_Count;
      --  Read only where Has_Created and Has_Changed say there is a date;
      --  the default is there so that a member being created has a value
      --  rather than whatever the stack held, and it is not a date anybody
      --  should see.
      Created, Changed      : Ada.Calendar.Time := No_Date;
      Has_Created           : Boolean := False;
      Has_Changed           : Boolean := False;
      Initial_Lines         : Count   := Unknown_Count;
      Current_Lines         : Count   := Unknown_Count;
      Modified_Lines        : Count   := Unknown_Count;
      Userid_Length         : Natural := 0;
      Userid                : String (1 .. 8) := [others => ' '];
   end record;

   --  Where a member's code page came from. From_Attribute is the member's
   --  own extended attribute, read when the directory entry file says
   --  nothing: that is how a member carried in on its own keeps what it knew.
   type Code_Page_Origin is
     (Unset, Recorded, From_Attribute, Default_Applied);

   type Record_Format is (Unspecified, Fixed, Variable, Undefined);

   --  Which numbering a member carries. ISPF keeps this with the data set
   --  rather than in the records, so the simulated PDS keeps it in the
   --  member's entry; where the number sits is Numbering's business
   --  (numbering.ads), which needs the record format to answer for STD.
   type Numbering_Kind is
     (Unnumbered,       --  no numbers anywhere
      ISPF_Standard,    --  NUM ON STD
      ISPF_Cobol,       --  NUM ON COB
      ISPF_Both,        --  NUM ON STD COB
      Wylbur);          --  WYLBUR edit format: numbers beside the text

   type Member_Attributes is record
      Stats       : Statistics;
      Has_Stats   : Boolean          := False;
      Format      : Record_Format    := Unspecified;
      Numbers     : Numbering_Kind   := Unnumbered;
      --  How many generations of this member the library is keeping, the
      --  current one included: 1 where only the current one is kept, 0 where
      --  nothing is recorded (Shmuel, 28 December 2026: "library:
      --  generations, statistics").
      Generations : Natural           := 0;
      Length      : Natural          := 0;        --  0 = not stated
      Page_Origin : Code_Page_Origin := Unset;
      Page_Length : Natural          := 0;
      Page        : String (1 .. 16) := [others => ' '];
      --  Two sources name different code pages. The one a user can see and
      --  fix wins, and the disagreement is reported rather than resolved
      --  silently.
      Page_Disagrees   : Boolean          := False;
      Attribute_Length : Natural          := 0;
      Attribute_Page   : String (1 .. 16) := [others => ' '];
      --  The size in octets where the holder knows it; 0 where it does not.
      Octet_Length      : Natural          := 0;
   end record;

   --  A member known to its holder and to nothing else: every field not
   --  known rather than zero.
   function No_Attributes return Member_Attributes;

   --  True when the attributes say something a file system cannot: a
   --  version, a change time, or a line count.
   function Says_Anything (A : Member_Attributes) return Boolean;

end Members;
