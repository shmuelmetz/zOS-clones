--  Dcf_Symbols -- the Symbols component: the symbols a document sets and the
--  system symbols the processor supplies (design.md section 1.2.2, "user
--  symbols, from .SE and .DV, and their values from earlier passes").
--
--  WHAT THE SPECIFICATION FIXES, and this package therefore does not choose:
--
--    * "Symbols whose names start with the dollar sign ($) are system
--      symbols, and they exist only in an uppercase form" -- entered in
--      lowercase, they are folded before resolution (SH35-0070-07, quoted in
--      document-processor.md section 3.2). So `$` is the one prefix a
--      document cannot take, which is what makes the processor's own symbols
--      impossible to hide or be hidden by.
--    * A symbol name holds at most 10 nonblank characters (same section).
--    * A value is text, held as characters and not as octets, and the length
--      operator counts characters (design.md section 2.4). Hence
--      Wide_Wide_String throughout: framework.md section 3 settles that
--      Wide_Character, the 16-bit BMP type, is the wrong one, and a document
--      needs plane 1 for Mathematical Alphanumeric Symbols.
--    * The character system symbols of document-processor.md section 3.2 are
--      supplied here: &$RB, &$FIGSP, &$WJ, &$ZWJ, &$ZWNJ, &$SHY, &$NBHY,
--      &$RLM, &$LRM, &$NDASH and &$MDASH, each the character that section
--      names.
--    * Values survive a pass boundary (design.md section 1.3: global state is
--      "carried over, which is what makes it global"), and the pass a value
--      was set on is kept, since a document may branch on &$PASS.
--
--  THE 256-CHARACTER LIMIT IS NOT INHERITED (decided 30 December 2026, from
--  the manuals). The original refuses a value over 256 characters -- 585 E,
--  "SYMBOL VALUE LONGER THAN 256 CHARACTERS" (SH35-0048-09) -- and the
--  Language Reference says where that number comes from: "The maximum number
--  of characters in an input line is 256 after all symbols have been
--  resolved. Only 256 characters per input line are read in from the input
--  file. If symbol substitution extends the input line past 256 characters,
--  any data past the 256-character mark is cut off and handled as the next
--  input line." The value limit is the INPUT LINE's limit, and the input
--  line's is the original's record format -- the same class as the 80-column
--  3270 line that makes the original's message identifier a parameter, which
--  script-command.md section 6 already declines to inherit ("ours has no such
--  excuse"). This implementation reads a line through the record I/O service,
--  whose length comes from the source, so it has no 256 of its own to
--  enforce; a cap here would be a number with nothing behind it. And in
--  characters it would not even be the original's number, whose 256 are
--  octets of EBCDIC.
--
--  WHAT IS NOT HERE, and where it is:
--
--    * The date and time symbols (&SYSYEAR and the rest) are INVOCATION state
--      and the clock is read once (design.md section 1.2.1, case 1). A
--      component that materialized them here would read the clock at each
--      substitution and print two dates in a document formatted across
--      midnight.
--    * &$LC is Composition's state (same section, case 2), and &$PASS is the
--      pass's own, held by the workspace and written by Begin_Pass alone
--      (case 4) -- which is why the pass a value was set on arrives here as an
--      argument rather than being read from somewhere. Every other system
--      symbol that names another component's state is answered by that
--      component. This package answers for what a document sets and for the
--      characters the processor supplies.
--    * &$N'HEBREW LETTER ALEF' -- a character by its Unicode name -- needs the
--      character-name lookup of framework.md section 3.1, which is ICU4C and
--      is not bound yet. Reference_Error says so rather than leaving the text
--      in the document.
--    * What a substitution pass does with a reference to a symbol nobody set
--      is specified where substitution is, not here: this package answers
--      whether a symbol is set and what its value is.
--
--  Written by Claude (Opus 5) for the zOS-clones project, 30 December 2026.

package Dcf_Symbols is

   type Table is tagged limited private;

   --  The pass a value belongs to. One, because a document's first pass is
   --  pass one; the limit is the command's passes-limit= (script-command.md
   --  section 4) and not this component's.
   subtype Pass_Number is Positive;

   --  The longest a symbol name may be: ten nonblank characters. Kept for the
   --  reason Dcf_Definitions.Name_Limit is kept, which is the macro call's
   --  ambiguity and not the manual's say-so: a symbol and a macro share the
   --  namespace the original keeps them both in, and a name that is legal for
   --  one must be legal for the other (framework.md section 8, rule 16;
   --  design.md section 2.5).
   Name_Limit : constant := 10;

   --  Start a table with the system symbols in place and nothing else set.
   procedure Start (T : in out Table);

   --  What .SE does. The name is as the document wrote it, without the
   --  leading &: a system symbol is folded to uppercase (the specification's
   --  rule, not a convenience), and a document's own symbol is not, because
   --  nothing says the document's namespace is case-blind.
   --
   --  Raises Reserved_Name where a document sets a $ name: that namespace is
   --  the processor's, and silently taking it is how a supplied character gets
   --  lost. Raises Bad_Name for a name that is empty, too long, or holds a
   --  blank.
   procedure Set (T     : in out Table;
                  Name  : Wide_Wide_String;
                  Value : Wide_Wide_String;
                  Pass  : Pass_Number := 1);

   --  The same, for the processor's own symbols. This is the only way a $ name
   --  is set, so a caller cannot reach it by accident.
   procedure Set_System (T     : in out Table;
                         Name  : Wide_Wide_String;
                         Value : Wide_Wide_String);

   function Is_Set (T : Table; Name : Wide_Wide_String) return Boolean;

   --  The value. Raises Undefined_Symbol, naming it, where nothing set it.
   function Value_Of (T : Table; Name : Wide_Wide_String)
      return Wide_Wide_String;

   --  The length operator's answer: characters, not octets, and not the
   --  octets a code page would make of them.
   function Length_Of (T : Table; Name : Wide_Wide_String) return Natural;

   --  The pass the value in force was set on, so that a document branching on
   --  &$PASS can be told what it is reading. Raises Undefined_Symbol.
   function Set_On (T : Table; Name : Wide_Wide_String) return Pass_Number;

   --  How many symbols are set, the system ones included.
   function Count (T : Table) return Natural;

   --  A reference the processor resolves itself, written in a document as
   --  &$U'05D0' or &$U'U+05D0' -- "the character at that code point, written
   --  in hexadecimal, with or without a U+ prefix" (document-processor.md
   --  section 3.1). The argument is what stands between the quotation marks.
   --
   --  Raises Reference_Error, naming what it read, for a code point that is
   --  not hexadecimal, is past U+10FFFF, or is a surrogate: a surrogate is not
   --  a character, and putting one in a document would make text that cannot
   --  be encoded.
   function Character_Of_Code_Point (Text : Wide_Wide_String)
      return Wide_Wide_Character;

   --  A character by its Unicode name, &$N'HEBREW LETTER ALEF'. Always raises
   --  Reference_Error today, saying that the name lookup is not built: the
   --  lookup is ICU4C's (framework.md section 3.1) and nothing binds it yet.
   --  It is declared because the specification requires the form, and a
   --  caller asking for it should be told what is missing rather than get
   --  "not a symbol".
   function Character_Of_Name (Name : Wide_Wide_String)
      return Wide_Wide_Character;

   Undefined_Symbol : exception;
   Reserved_Name    : exception;
   Bad_Name         : exception;
   Reference_Error  : exception;

private

   type Value_Access is access Wide_Wide_String;

   type Symbol is record
      Name  : Value_Access;
      Value : Value_Access;
      Pass  : Pass_Number := 1;
   end record;

   type Symbol_Array is array (Positive range <>) of Symbol;
   type Symbol_Array_Access is access Symbol_Array;

   type Table is tagged limited record
      Held : Symbol_Array_Access;
      Used : Natural := 0;
   end record;

end Dcf_Symbols;
