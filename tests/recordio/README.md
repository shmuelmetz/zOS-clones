# Record I/O tests

The service is tested by `recordio/tests/t_records.adb`, which calls
`Record_IO`; `t-records.rex` here tests `recio`, its first standalone caller
(framework.md section 4.1), through the interface a user meets. The division
is rule 13 of framework.md section 8: a test calls the thing it tests, and a
process belongs in a test only where the command's own interface is the
subject.

**The service** (`recordio/tests/t_records.adb`): fixed records written to the
record length and padded with the page's own space, and read back whole, with
the pad octet taken from the page -- X'40' in EBCDIC 037 and X'20' in Latin-1,
which is why `Space_In` exists; variable records, each with its four-octet
descriptor, which describes the record and is not part of it; an undefined
member read as one record; a record asked for that is not there; a read
refused where no record length is recorded, since none is guessed; a member
whose octets do not divide into whole records refused with both numbers; a
record too long for the record length refused rather than truncated; an octet
ISO 8859-8 leaves undefined reported with its position, with nothing
substituted for it, and `First_Undefined` answering before the conversion is
asked for; a character Latin-1 cannot hold refused rather than transliterated;
and text through a page and back unchanged.

**The command** (`t-records.rex`): the file `--build` writes and the count it
reports; the lines `--records` prints, each with a record's number, length and
text; the hex it prints where no code page is given, which is what makes the
EBCDIC and the X'40' padding visible to a user; a refusal reported in the
command's own voice, `recio: ...` rather than the run-time's
`raised RECORD_IO.NO_LENGTH`; and no arguments as usage with exit 2.

The PDS's own use of the service -- `pdsutil --records`, reading a member as
the records its entry describes -- is tested in
`tests/pds/t-library-properties.rex`.
