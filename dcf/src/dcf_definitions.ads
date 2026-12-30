--  Dcf_Definitions -- the Definitions component: the macros a document
--  defines, and the tags that are macros (design.md section 1.2.2). The
--  mechanism it holds is specified in macros.md, from the *DCF: SCRIPT/VS
--  Text Programmer's Guide* SH35-0069-3, chapter 23.
--
--  WHAT THE SPECIFICATION FIXES, and this package therefore does not choose:
--
--    * A macro is a named sequence of INPUT LINES, not a text substitution:
--      "A macro instruction can consist of SCRIPT/VS control words, GML
--      markup, symbols, text lines, and other macros" (macros.md section 1).
--      So a line is held as it was written, and nothing here resolves a
--      symbol in it: the inline form carries an implied .SU OFF, and what the
--      other two forms resolve they resolve before a line reaches this
--      component.
--    * "A macro name can be up to 10 nonblank characters long, without
--      imbedded blanks or special characters, and is not case sensitive. That
--      is, the macro name ABC is the same as the macro name abc" (section 2).
--      Hence Folded: a name is matched case-blind, which a document's own
--      SYMBOL name is not (Dcf_Symbols). The difference is the original's and
--      is kept, because a document relies on both halves of it.
--    * A line carries a SUBSCRIPT, and "when the macro is used, it is executed
--      in subscript order, which is not necessarily the sequence in which the
--      macro lines were entered" (section 3). So Line and Subscript_Of answer
--      in subscript order whatever order the lines arrived in, and a
--      subscript already taken is replaced -- which is how a document changes
--      one line of a macro "without having to respecify the entire macro
--      definition".
--    * A generated subscript uses "an increment of 10, starting at 10".
--    * Macro text is characters, so a macro may be written in any script
--      (design.md section 2.4), hence Wide_Wide_String.
--
--  WHAT THIS PACKAGE DECIDES, since the guide does not:
--
--    * A generated subscript is the next ten PAST THE HIGHEST a macro already
--      holds, so that a generated line always lands after the lines already
--      there and never replaces one. "Starting at 10" is the empty macro's
--      case of that rule.
--    * A name is refused for a blank and for nothing else. "Without imbedded
--      blanks or special characters" is the guide's whole statement of it and
--      what counts as special is not said there, so refusing more would be
--      inventing a rule (macros.md section 7, item 2).
--
--  WHAT IS NOT HERE, and where it is: whether macro substitution is on, which
--  is the run's state and not a property of a definition; running a macro,
--  which is the input stack's; and the local symbols a call is given (&*, &*0,
--  &*1 ...), which are Symbols' with the call's own set.
--
--  Written by Claude (Opus 5) for the zOS-clones project, 30 December 2026.

package Dcf_Definitions is

   type Table is tagged limited private;

   --  The longest a macro name may be: ten nonblank characters. KEPT WITH A
   --  REASON, as framework.md section 8 rule 16 requires of any capacity
   --  limit -- and the reason is not that the manual states it. The original
   --  reads `.cecenter this line` as `.ce center this line` unless the
   --  characters "form a valid macro name", in which case the macro runs
   --  instead (SH35-0070-07). An eleventh character would enlarge the set of
   --  valid names, so a line a document already has could change meaning.
   --  design.md section 2.5 holds the case.
   Name_Limit : constant := 10;

   --  A macro line's subscript. Positive because the guide gives no upper
   --  bound and this component has no reason to invent one.
   subtype Subscript is Positive;

   --  The increment a generated subscript uses.
   Generated_Increment : constant := 10;

   procedure Start (T : in out Table);

   --  Define one line at a subscript the document gave. A subscript already
   --  held is replaced; one that is not is inserted in its place in subscript
   --  order.
   procedure Define_Line (T    : in out Table;
                          Name : Wide_Wide_String;
                          At_Subscript : Subscript;
                          Text : Wide_Wide_String);

   --  Define one line at a generated subscript: .dm echo( ), and every line
   --  of the one-line and inline forms, which carry no subscripts.
   procedure Add_Line (T    : in out Table;
                       Name : Wide_Wide_String;
                       Text : Wide_Wide_String);

   --  Forget a macro's lines, keeping the name defined. The inline form
   --  "requires that you completely define the macro each time", which is
   --  this followed by the lines.
   procedure Clear (T : in out Table; Name : Wide_Wide_String);

   --  .DM name OFF: "Deletes a macro definition" -- the name included, so
   --  that a call on it afterwards is an undefined macro and not an empty
   --  one. A name nobody defined is not an error: there is nothing to report
   --  and nothing to do.
   procedure Delete (T : in out Table; Name : Wide_Wide_String);

   --  .DM name(n) OFF: "or a line from a definition". A subscript the macro
   --  does not hold is not an error, for the same reason. The lines that
   --  remain keep their own subscripts: the point of a subscript is that a
   --  document named it.
   procedure Delete_Line (T : in out Table;
                          Name : Wide_Wide_String;
                          At_Subscript : Subscript);

   function Is_Defined (T : Table; Name : Wide_Wide_String) return Boolean;

   --  How many lines the macro holds. Raises No_Such_Macro.
   function Line_Count (T : Table; Name : Wide_Wide_String) return Natural;

   --  The Index'th line IN SUBSCRIPT ORDER, which is the order it runs in.
   --  Raises No_Such_Macro, and No_Such_Line for an index past the last.
   function Line (T : Table; Name : Wide_Wide_String; Index : Positive)
      return Wide_Wide_String;

   --  That line's subscript, which trace=macro prints beside it.
   function Subscript_Of (T : Table; Name : Wide_Wide_String;
                          Index : Positive) return Subscript;

   --  The name as it is matched: folded, so that a diagnostic says what was
   --  looked for rather than what one caller happened to type.
   function Folded (Name : Wide_Wide_String) return Wide_Wide_String;

   --  How many macros are defined.
   function Count (T : Table) return Natural;

   No_Such_Macro : exception;
   No_Such_Line  : exception;
   Bad_Name      : exception;

private

   type Text_Access is access Wide_Wide_String;

   type Macro_Line is record
      At_Subscript : Subscript := 1;
      Text         : Text_Access;
   end record;

   type Line_Array is array (Positive range <>) of Macro_Line;
   type Line_Array_Access is access Line_Array;

   type Macro is record
      Name  : Text_Access;
      Lines : Line_Array_Access;
      Used  : Natural := 0;
   end record;

   type Macro_Array is array (Positive range <>) of Macro;
   type Macro_Array_Access is access Macro_Array;

   type Table is tagged limited record
      Held : Macro_Array_Access;
      Used : Natural := 0;
   end record;

end Dcf_Definitions;
