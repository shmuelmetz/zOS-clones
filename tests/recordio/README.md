# Record I/O tests

`t-records.rex` drives the shared record I/O service through `recio`, its
first standalone caller (framework.md section 4.1).

What it checks, in the order the program runs: fixed records written to the
record length and padded with the page's own space, and read back whole;
the octets shown as octets where no code page is given, so the EBCDIC and the
X'40' padding are visible; variable records, each with its four-octet
descriptor, which describes the record and is not part of it; an undefined
member read as one record; a read refused where the record format or the
record length is not recorded, since neither is guessed; a member whose
octets do not divide into whole records refused with the count, and the count
agreeing in number ("1 whole record and 1 octet over"); a record too long for
the record length refused rather than truncated; an octet ISO 8859-8 leaves
undefined reported with its position and value, with nothing substituted for
it; and a Hebrew character refused on the way into code page 1047, which
cannot hold it, rather than transliterated.

The PDS's own use of the service -- `pdsutil --records`, reading a member as
the records its entry describes -- is tested in `tests/pds/t-library-properties.rex`.
