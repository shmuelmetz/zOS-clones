--  Lines -- an ordered sequence of lines, with insert, delete, replace and
--  append over them: the one part the editors' workspace and DCF's are agreed
--  to share (framework.md section 4.2, dcf/design.md section 1.7).
--
--  Shmuel, 28 December 2026: "Operations on lines [are] needed for workspaces
--  but they need not be [in the] simulated pds". So this is not the library's
--  and not a source's: the simulated PDS hands over a member's octets and
--  takes new octets back, and a source is read rather than edited.
--
--  THE SEQUENCE ONLY. dcf/design.md section 1.7 leaves open whether Lines is
--  one package or two, a sequence and an editing history over it: "The
--  editors decide that; DCF uses the sequence either way." This is the half
--  that is settled whichever way that goes. Nothing here forecloses a history
--  over it, because every operation names a position and carries its own
--  text, which is what a history would have to record.
--
--  NOT sequence numbers (same section: "Sequence numbers are not part of what
--  they share"). A position here is PHYSICAL -- the ordinal of the line in
--  the sequence -- and it moves when a line is inserted or deleted ahead of
--  it. A recorded number is a different datum, as it is in a source
--  (sources.ads, Physical_Line beside Sequence_Number_Of), and a caller that
--  keeps numbers keeps them itself.
--
--  Sources.Line_Stores is the READING side of the same shape: it holds the
--  lines a source was read into, with the numbers and modification levels
--  found in them, and it has no insert, delete or replace because nothing
--  edits a source. The two are not merged: one answers for what was read, the
--  other for what is being changed.
--
--  Written by Claude (Opus 5) for the zOS-clones project, 30 December 2026.

package Lines is

   type Sequence is tagged limited private;

   --  How many lines there are. An empty sequence is a sequence: a workspace
   --  starts empty and appending to it is the ordinary first operation.
   function Count (S : Sequence) return Natural;

   --  Whether that position names a line of this sequence. A caller that
   --  would otherwise have to catch No_Such_Line to find out asks this.
   function Exists (S : Sequence; Position : Positive) return Boolean;

   --  The text of a line. Raises No_Such_Line, naming the position and the
   --  count, where there is no such line: a caller asking for line 10 of four
   --  has a bug, and answering line 4 instead would hide it.
   function Text (S : Sequence; Position : Positive) return String;

   --  A line at the end.
   procedure Append (S : in out Sequence; Text : String);

   --  A line where Before is now, so the line that was there becomes the one
   --  after it. Before = 1 puts a line at the front, and Before = Count + 1
   --  is the same line as Append, which is allowed because both read
   --  naturally at a call site. Raises No_Such_Line past that.
   procedure Insert (S : in out Sequence; Before : Positive; Text : String);

   --  New text for a line. The count does not change; nothing else does
   --  either. Raises No_Such_Line where there is no such line.
   procedure Replace (S : in out Sequence; Position : Positive; Text : String);

   --  One line, or a range of them, out of the sequence. The lines after
   --  close up, so the positions after a delete name different lines -- that
   --  is what a physical position is.
   --
   --  A range is refused WHOLE where either end does not exist: deleting
   --  3 .. 10 of a sequence of four deletes nothing (framework.md section 8,
   --  rule 0e, a failed command changes nothing). From > To deletes nothing
   --  and is not an error: it is the empty range, as in a loop.
   procedure Delete (S : in out Sequence; Position : Positive);
   procedure Delete (S : in out Sequence; From, To : Positive);

   --  Every line out, the sequence empty again.
   procedure Clear (S : in out Sequence);

   --  No line at that position. The text names the position and the count,
   --  since both are needed to see what went wrong.
   No_Such_Line : exception;

private

   type Line_Access is access String;

   type Line_Array is array (Positive range <>) of Line_Access;
   type Line_Array_Access is access Line_Array;

   --  Grown by doubling, as Sources.Line_Stores is: a sequence is edited many
   --  times and the cost that matters is the editing, not the growing.
   type Sequence is tagged limited record
      Held : Line_Array_Access;
      Used : Natural := 0;
   end record;

end Lines;
