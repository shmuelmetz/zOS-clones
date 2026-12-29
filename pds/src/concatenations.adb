--  Concatenations -- body. See concatenations.ads.

with Diagnostics;
with System; use type System.Address;

package body Concatenations is

   procedure Check_Room (C : Chain) is
   begin
      if C.Used = Maximum_Parts then
         Diagnostics.Fail
           (Too_Many_Parts'Identity,
            "a concatenation takes at most" & Natural'Image (Maximum_Parts) &
            " parts");
      end if;
   end Check_Room;

   procedure Append (C : in out Chain; Part : Libraries.Library_Access) is
   begin
      Check_Room (C);
      C.Used := C.Used + 1;
      C.Parts (C.Used) := (Sort => A_Library, Held => Part);
   end Append;

   --  Can Target be reached from Here, Here itself counting? A chain is a
   --  tree while it is being built and the parts are few, so this walks it.
   function Reaches (Here : Chain; Target : System.Address) return Boolean is
   begin
      if Here'Address = Target then
         return True;
      end if;
      for I in 1 .. Here.Used loop
         if Here.Parts (I).Sort = A_Concatenation
           and then Reaches (Here.Parts (I).Nested.all, Target)
         then
            return True;
         end if;
      end loop;
      return False;
   end Reaches;

   procedure Append (C : in out Chain; Part : Chain_Access) is
   begin
      Check_Room (C);
      --  A CYCLE IS REFUSED HOWEVER DEEP. Adding a chain that can reach this
      --  one -- itself, or one holding it at any depth -- would make a
      --  lookup search for ever. It is caught here, where the part can still
      --  be refused, and not when a name is looked up.
      if Reaches (Part.all, C'Address) then
         Diagnostics.Fail
           (Circular'Identity,
            (if Part.all'Address = C'Address
             then "a concatenation cannot contain itself"
             else "that concatenation holds this one, at some depth: " &
                  "adding it would make a search for a name that no part " &
                  "has run for ever"));
      end if;
      C.Used := C.Used + 1;
      C.Parts (C.Used) := (Sort => A_Concatenation, Nested => Part);
   end Append;

   function Part_Count (C : Chain) return Natural is (C.Used);

   procedure Check_Index (C : Chain; Index : Positive) is
   begin
      if Index > C.Used then
         Diagnostics.Fail
           (Libraries.Not_Found'Identity,
            "this concatenation has" & Natural'Image (C.Used) &
            " parts; there is no number" & Positive'Image (Index));
      end if;
   end Check_Index;

   function Sort_Of_Part (C : Chain; Index : Positive) return Part_Sort is
   begin
      Check_Index (C, Index);
      return C.Parts (Index).Sort;
   end Sort_Of_Part;

   --  A nested concatenation has no space of its own either: its own parts
   --  are where the allocation lives, and whoever wants those asks it.
   function Part_Space (C : Chain; Index : Positive) return Libraries.Space is
   begin
      Check_Index (C, Index);
      case C.Parts (Index).Sort is
         when A_Library       => return C.Parts (Index).Held.Space_Of;
         when A_Concatenation => return (Level => Libraries.Space_Level, Modelled => False, others => 0);
      end case;
   end Part_Space;

   function Part_Kind (C : Chain; Index : Positive) return String is
   begin
      Check_Index (C, Index);
      case C.Parts (Index).Sort is
         when A_Library     => return C.Parts (Index).Held.Kind;
         when A_Concatenation => return "concatenation";
      end case;
   end Part_Kind;

   --  Does this part answer to the name? A nested chain answers when any of
   --  its own parts does.
   function Answers (P : Part; Name : String) return Boolean is
     (case P.Sort is
         when A_Library     => P.Held.Has_Member (Name),
         when A_Concatenation => Has_Member (P.Nested.all, Name));

   function Part_Holding (C : Chain; Name : String) return Natural is
   begin
      for I in 1 .. C.Used loop
         if Answers (C.Parts (I), Name) then
            return I;      --  the first part holding it wins, as on z/OS
         end if;
      end loop;
      return 0;
   end Part_Holding;

   function Has_Member (C : Chain; Name : String) return Boolean is
     (Part_Holding (C, Name) /= 0);

   function Holding_Library (C : Chain; Name : String)
      return Libraries.Library_Access
   is
      I : constant Natural := Part_Holding (C, Name);
   begin
      if I = 0 then
         Diagnostics.Fail
           (Libraries.Not_Found'Identity,
            "no part of this concatenation has a member named """ &
            Name & """");
      end if;
      case C.Parts (I).Sort is
         when A_Library =>
            return C.Parts (I).Held;
         when A_Concatenation =>
            --  Descend: a member always lives in a container, however many
            --  concatenations stand between.
            return Holding_Library (C.Parts (I).Nested.all, Name);
      end case;
   end Holding_Library;

   function Canonical_Name (C : Chain; Name : String) return String is
     (Holding_Library (C, Name).Canonical_Name (Name));

   --  From the part the member was found in: the attributes describe what was
   --  opened, not the first part of the list (framework.md 4.1).
   function Attributes (C : Chain; Name : String)
      return Members.Member_Attributes
     is (Holding_Library (C, Name).Attributes (Name));

   function Content (C : Chain; Name : String) return String is
     (Holding_Library (C, Name).Content (Name));

   --  How many members a part offers, and the Nth of them, so that counting
   --  and naming work alike for a container and for a nested chain.
   function Part_Member_Count (P : Part) return Natural is
     (case P.Sort is
         when A_Library     => P.Held.Member_Count,
         when A_Concatenation => Member_Count (P.Nested.all));

   function Part_Member_Name (P : Part; Index : Positive) return String is
     (case P.Sort is
         when A_Library     => P.Held.Member_Name (Index),
         when A_Concatenation => Member_Name (P.Nested.all, Index));

   --  A name is counted once, from the part that wins. Walking the parts
   --  rather than keeping a table means a part that changes underneath is
   --  never reported from stale notes.
   function Wins_Here (C : Chain; At_Part : Positive; Name : String)
      return Boolean is
   begin
      for I in 1 .. At_Part - 1 loop
         if Answers (C.Parts (I), Name) then
            return False;   --  an earlier part already answers to this name
         end if;
      end loop;
      return True;
   end Wins_Here;

   function Member_Count (C : Chain) return Natural is
      Total : Natural := 0;
   begin
      for P in 1 .. C.Used loop
         for M in 1 .. Part_Member_Count (C.Parts (P)) loop
            if Wins_Here (C, P, Part_Member_Name (C.Parts (P), M)) then
               Total := Total + 1;
            end if;
         end loop;
      end loop;
      return Total;
   end Member_Count;

   function Member_Name (C : Chain; Index : Positive) return String is
      Seen : Natural := 0;
   begin
      for P in 1 .. C.Used loop
         for M in 1 .. Part_Member_Count (C.Parts (P)) loop
            declare
               Name : constant String := Part_Member_Name (C.Parts (P), M);
            begin
               if Wins_Here (C, P, Name) then
                  Seen := Seen + 1;
                  if Seen = Index then
                     return Name;
                  end if;
               end if;
            end;
         end loop;
      end loop;
      Diagnostics.Fail
        (Libraries.Not_Found'Identity,
         "this concatenation holds" & Natural'Image (Member_Count (C)) &
         " members; there is no number" & Positive'Image (Index));
      return "";
   end Member_Name;

   function Cannot_Represent (C : Chain) return String is
      --  Named part by part: a caller writing to a concatenation writes to
      --  one of its parts, and needs to know which loses what.
      function Gather (From : Positive) return String is
         Mine : constant String :=
           (case C.Parts (From).Sort is
               when A_Library     => C.Parts (From).Held.Cannot_Represent,
               when A_Concatenation =>
                 Cannot_Represent (C.Parts (From).Nested.all));
         Here : constant String :=
           (if Mine = "" then "" else Part_Kind (C, From) & ": " & Mine);
      begin
         if From = C.Used then
            return Here;
         elsif Here = "" then
            return Gather (From + 1);
         else
            declare
               Rest : constant String := Gather (From + 1);
            begin
               return (if Rest = "" then Here else Here & "; " & Rest);
            end;
         end if;
      end Gather;
   begin
      if C.Used = 0 then
         return "";
      end if;
      return Gather (1);
   end Cannot_Represent;

   ------------------------------------------------------------------
   --  What is behind the winner, and where a write goes
   ------------------------------------------------------------------

   function Next_Part_Holding (C : Chain; Name : String; After : Natural)
      return Natural is
   begin
      for I in After + 1 .. C.Used loop
         if Answers (C.Parts (I), Name) then
            return I;
         end if;
      end loop;
      return 0;
   end Next_Part_Holding;

   function Parts_Holding (C : Chain; Name : String) return Natural is
      Found : Natural := 0;
      At_Part : Natural := Part_Holding (C, Name);
   begin
      while At_Part /= 0 loop
         Found := Found + 1;
         At_Part := Next_Part_Holding (C, Name, At_Part);
      end loop;
      return Found;
   end Parts_Holding;

   function Library_Of_Part (C : Chain; Index : Positive)
      return Libraries.Library_Access is
   begin
      Check_Index (C, Index);
      case C.Parts (Index).Sort is
         when A_Library       => return C.Parts (Index).Held;
         --  A nested chain's own first part, since a part has to denote a
         --  library for a caller to do anything with it.
         when A_Concatenation => return Library_Of_Part
                                         (C.Parts (Index).Nested.all, 1);
      end case;
   end Library_Of_Part;

   function Part_Written_To (C : Chain) return Natural is
     (if C.Used = 0 then 0 else 1);

   function Shadows_On_Write (C : Chain; Name : String) return Natural is
   begin
      --  What the write would hide: a copy in a later part. A copy in the
      --  first part is not hidden by a write to the first part -- it is
      --  replaced, which is the caller's own business.
      return Next_Part_Holding (C, Name, 1);
   end Shadows_On_Write;

   --  The first part's library, which is where a write goes, with the
   --  diagnostic a chain with no parts deserves.
   function Target (C : Chain) return Libraries.Library_Access is
   begin
      if C.Used = 0 then
         Diagnostics.Fail
           (Libraries.Not_Found'Identity,
            "this concatenation has no parts, so there is nowhere to write");
      end if;
      return Library_Of_Part (C, 1);
   end Target;

   function Writable (C : Chain) return Boolean is
     (C.Used /= 0 and then Target (C).Writable);

   procedure Add_Member
     (C       : in out Chain;
      Name    : String;
      Content : String;
      A       : Members.Member_Attributes) is
   begin
      Target (C).Add_Member (Name, Content, A);
   end Add_Member;

   procedure Replace_Member
     (C       : in out Chain;
      Name    : String;
      Content : String;
      A       : Members.Member_Attributes) is
   begin
      Target (C).Replace_Member (Name, Content, A);
   end Replace_Member;

   procedure Delete_Member (C : in out Chain; Name : String) is
   begin
      --  Only out of the first part. A name a read would find further down
      --  is not this part's to delete, and reaching into part 3 because
      --  part 1 has nothing of that name would be the worst kind of
      --  helpfulness.
      if not Target (C).Has_Member (Name) then
         Diagnostics.Fail
           (Libraries.Not_Found'Identity,
            "part 1 (" & Part_Kind (C, 1) & ") has no member named """ &
            Name & """" &
            (if Part_Holding (C, Name) = 0 then ""
             else ", though part" &
                  Natural'Image (Part_Holding (C, Name)) & " (" &
                  Part_Kind (C, Part_Holding (C, Name)) & ") has one." &
                  " A write goes to the first part, so deleting it there is" &
                  " not this chain's to do: ask that library") &
            ". Nothing was deleted");
      end if;
      Target (C).Delete_Member (Name);
   end Delete_Member;

   procedure Save (C : in out Chain) is
   begin
      if C.Used /= 0 then
         Target (C).Save;
      end if;
   end Save;

   function Statistics_Held (C : Chain; Name : String)
      return Libraries.Statistics_Support is
     (Holding_Library (C, Name).Statistics_Held);

   function Statistics_Mapping (C : Chain; Name : String) return String is
     (Holding_Library (C, Name).Statistics_Mapping);

end Concatenations;
