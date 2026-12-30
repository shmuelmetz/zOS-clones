--  Sources.Opening -- body. See sources-opening.ads.

with Members;
with Numbering;
with Sources.Member;
with Sources.Sequenced;
with Sources.Wylbur;

package body Sources.Opening is

   use all type Members.Numbering_Kind;

   --  One library, one member, and the numbering the member records.
   function Open_Held
     (Held : not null Libraries.Library_Access;
      Name : String;
      Cobol_Field : Boolean := False) return Source_Access
   is
      Held_Name : constant String := Held.Canonical_Name (Name);
      Attr      : constant Members.Member_Attributes :=
        Held.Attributes (Held_Name);
   begin
      case Attr.Numbers is
         when Unnumbered =>
            --  Nothing recorded: the member itself.
            return null;

         when Members.Wylbur =>
            return new Sources.Wylbur.Handle'
              (Sources.Wylbur.Open_Member
                 (Held_Name, Held.Content (Held_Name), Attr, Held.Kind));

         when ISPF_Standard | ISPF_Cobol | ISPF_Both =>
            declare
               --  Which field is THE number: the standard one, unless the
               --  caller asked for the COBOL field of a member that has
               --  both.
               Which : constant Members.Numbering_Kind :=
                 (if Cobol_Field then ISPF_Cobol else Attr.Numbers);
               --  The NUMBER's columns, which are the field's last two
               --  short where the member carries statistics: there the last
               --  two hold the line's modification level, and reading them
               --  as part of the number turns line 400 at level 02 into
               --  line 40_002 (framework.md section 4.1, SC19-3621-70).
               Where : constant Numbering.Field :=
                 (if Which = ISPF_Cobol
                  then Numbering.Cobol_Field
                  else Numbering.Number_Field
                         (Attr.Format, Attr.Length, Attr.Has_Stats));
               --  Where the field ends, as the line stores want it: 0
               --  where there is no level. A COBOL field has none, and
               --  Level_Field answers an EMPTY field -- First past Last --
               --  for a member with no statistics, which is the same thing
               --  said in the numbering package's own terms.
               Level_End : constant Natural :=
                 (if Which = ISPF_Cobol then 0
                  else
                    (declare
                       L : constant Numbering.Field :=
                         Numbering.Level_Field
                           (Attr.Format, Attr.Length, Attr.Has_Stats);
                     begin
                       (if L.Last >= L.First then L.Last else 0)));
            begin
               return new Sources.Sequenced.Handle'
                 (Sources.Sequenced.Open_Member
                    (Held_Name, Held.Content (Held_Name), Attr, Held.Kind,
                     Sources.Sequenced.Column (Where.First),
                     Sources.Sequenced.Column (Where.Last),
                     --  Where the field ends, which is past the number when
                     --  the member carries statistics: those two columns are
                     --  the line's modification level, and they are read and
                     --  kept rather than dropped or read as data.
                     Level_Last => Level_End));
            end;
      end case;
   end Open_Held;

   function Open
     (From : not null Concatenations.Chain_Access; Name : String)
      return Source_Access
   is
      --  The chain says which part answers; what the member carries is then
      --  that part's business.
      Held  : constant Libraries.Library_Access :=
        Concatenations.Holding_Library (From.all, Name);
      Ready : constant Source_Access := Open_Held (Held, Name);
   begin
      if Ready /= null then
         return Ready;
      end if;
      return new Sources.Member.Handle'(Sources.Member.Open (From, Name));
   end Open;

   function Open
     (From : not null Libraries.Library_Access; Name : String)
      return Source_Access
   is
      Ready : constant Source_Access := Open_Held (From, Name);
   begin
      if Ready /= null then
         return Ready;
      end if;
      --  An unnumbered member is read as a member, which needs a
      --  concatenation: one library is a concatenation of one part, as a DD
      --  naming one data set is (sources.ads).
      declare
         Chain : constant Concatenations.Chain_Access :=
           new Concatenations.Chain;
      begin
         Concatenations.Append (Chain.all, From);
         return new Sources.Member.Handle'(Sources.Member.Open (Chain, Name));
      end;
   end Open;

   function Open_Cobol
     (From : not null Libraries.Library_Access; Name : String)
      return Source_Access
   is
      Attr : constant Members.Member_Attributes :=
        From.Attributes (From.Canonical_Name (Name));
   begin
      if Attr.Numbers /= ISPF_Both then
         raise Constraint_Error with
           "member " & From.Canonical_Name (Name) & " carries " &
           Numbering.Image (Attr.Numbers) &
           " numbering, which has no COBOL field to choose beside the" &
           " standard one";
      end if;
      return Open_Held (From, Name, Cobol_Field => True);
   end Open_Cobol;

end Sources.Opening;
