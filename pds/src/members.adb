--  Members -- body. See members.ads.

package body Members is

   function No_Attributes return Member_Attributes is
      Fresh : Member_Attributes;
      --  Never assigned, and that is the point: the record's own defaults say
      --  "not known" for every field.
      pragma Warnings (Off, Fresh);
   begin
      return Fresh;
   end No_Attributes;

   function Says_Anything (A : Member_Attributes) return Boolean is
     (A.Stats.Version /= Unknown_Count
      or else A.Stats.Has_Changed
      or else A.Stats.Current_Lines /= Unknown_Count);

end Members;
