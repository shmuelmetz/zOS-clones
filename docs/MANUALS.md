# The reference manuals

Every manual this project is specified from, with where it is on the machine
it is read on and where anyone else may fetch it. Shmuel's rule, 30 December
2026: "Every project should include the link to reference manuals: locally as
full paths and in github as urls."

Two things to know before using the table.

**A URL here was checked, on 30 December 2026.** Each one answered 200; the
four on IBM's print server were also found by reading that directory's own
listing. A manual whose URL cannot be checked is listed all the same, saying
so, rather than left out or given a guessed address.

**A local path is written with environment variables** -- `%LOCALAPPDATA%`,
`%USERPROFILE%` -- and not with a home directory, because this file is public
and a user name is not the project's to publish. They are full paths once the
shell expands them, and they are the same on any Windows account; on Linux and
macOS the manuals are wherever that machine keeps them, so a reader there
takes the URL column.

## Where the local copies are

| Root | What is in it |
|---|---|
| `%LOCALAPPDATA%\manuals\z_OS_V3R2.text\` | the z/OS V3R2 set as extracted text, one `.pdf.txt` per manual, **which is what to grep.** `z_OS_V3R2.tsv` is the index, and its first line (`#root`) names the directory holding the PDFs themselves |
| `%USERPROFILE%\Documents\IBM\zOS\V3R2\zOS320-Indexed-PDF-package-(2026-07-31)\` | those PDFs -- read a syntax diagram here, since the extraction turns one into rubble |
| `%USERPROFILE%\Documents\DCF\` | four older DCF manuals fetched by hand, with `PROVENANCE.md` beside them. Scanned, with an OCR text layer that `pdftotext` extracts usefully |

Five of the catalogue's DCF text extractions are empty -- one line of form
feeds -- so a text file is checked for text (`grep -c ""`) before it is called
a source. The PDF is there in every such case.

## The manuals

The local column gives the file name; put it after the root its table row
names. A `.pdf.txt` lives under the first root, a `.pdf` under the second or
third.

### DCF -- the Release 4.0 level this project targets

| FORM | Title | Local | URL |
|---|---|---|---|
| SH35-0070-07 | *SCRIPT/VS Language Reference* | `IBM-Document-Composition-Facility-SCRIPT-VS-Language-Reference-SH35-0070-07.pdf` | <https://www.ibm.com/docs/en/SSLTBW_3.2.0/pdf/IBM-Document-Composition-Facility-SCRIPT-VS-Language-Reference-SH35-0070-07.pdf> |
| SH35-0069-06 | *SCRIPT/VS Text Programmer's Guide* | `IBM-Document-Composition-Facility-SCRIPT-VS-Text-Programmers-Guide-SH35-0069-06.pdf` (text extraction empty; read the PDF) | <https://www.ibm.com/docs/en/SSLTBW_3.2.0/pdf/IBM-Document-Composition-Facility-SCRIPT-VS-Text-Programmers-Guide-SH35-0069-06.pdf> |
| SH35-0048-09 | *DCF / Document Library Facility Messages* | `IBM-Document-Composition-Facility-Document-Library-Facility-Messages-SH35-0048-09.pdf` | <https://www.ibm.com/docs/en/SSLTBW_3.2.0/pdf/IBM-Document-Composition-Facility-Document-Library-Facility-Messages-SH35-0048-09.pdf> |
| SH20-9187-06 | *GML Starter Set Reference* | `IBM-Document-Composition-Facility-Generalized-Markup-Language-GML-Starter-Set-Reference-SH20-9187-06.pdf` (text extraction empty; read the PDF) | <https://www.ibm.com/docs/en/SSLTBW_3.2.0/pdf/IBM-Document-Composition-Facility-Generalized-Markup-Language-GML-Starter-Set-Reference-SH20-9187-06.pdf> |
| G544-3305-00 | *GML Application Guide* | `IBM-Document-Composition-Facility-Generalized-Markup-Language-Application-Guide-G544-3305-00.pdf` (text extraction empty; read the PDF) | <https://www.ibm.com/docs/en/SSLTBW_3.2.0/pdf/IBM-Document-Composition-Facility-Generalized-Markup-Language-Application-Guide-G544-3305-00.pdf> |

### DCF -- the older levels, fetched by hand

These four are the only copies of their titles on the machine: the catalogue
holds no DCF User's Guide at any level, and no SH35-0050.

| FORM | Title | Local (`%USERPROFILE%\Documents\DCF\`) | URL |
|---|---|---|---|
| SH35-0069-3 | *SCRIPT/VS Text Programmer's Guide*, Release 3, June 1986 | `SH35-0069-3_Document_Composition_Facility_SCRIPT_VS_Text_Programmers_Guide_Rel_3_Jun86.pdf` | <https://public.dhe.ibm.com/printers/products/os390/SH35-0069-3_Document_Composition_Facility_SCRIPT_VS_Text_Programmers_Guide_Rel_3_Jun86.pdf> |
| SH35-0050-2 | *GML Implementation Guide*, Release 3, March 1985 | `SH35-0050-2_Document_Composition_Facility_Generalized_Markup_Language_Implementation_Guide_Rel_3_Mar85.pdf` | <https://public.dhe.ibm.com/printers/products/os390/SH35-0050-2_Document_Composition_Facility_Generalized_Markup_Language_Implementation_Guide_Rel_3_Mar85.pdf> |
| SH20-9161-0 | *Document Composition Facility User's Guide*, July 1978 | `SH20-9161-0_Document_Composition_Facility_Users_Guide_Jul78.pdf` | <https://public.dhe.ibm.com/printers/products/os390/SH20-9161-0_Document_Composition_Facility_Users_Guide_Jul78.pdf> |
| GH20-9175-1 | *DCF Release 2 Program Summary*, October 1979 | `GH20-9175-1_Document_Composition_Facility_Rel_2_Program_Summary_Oct79.pdf` | <https://public.dhe.ibm.com/printers/products/os390/GH20-9175-1_Document_Composition_Facility_Rel_2_Program_Summary_Oct79.pdf> |

### ISPF

| FORM | Title | Local | URL |
|---|---|---|---|
| SC19-3621-70 | *z/OS ISPF Edit and Edit Macros* | `f54em00_v3r2.pdf` | <https://www.ibm.com/docs/en/SSLTBW_3.2.0/pdf/f54em00_v3r2.pdf> |
| SC19-3619-70 | *z/OS ISPF Dialog Developer's Guide and Reference* | `f54dg00_v3r2.pdf` | <https://www.ibm.com/docs/en/SSLTBW_3.2.0/pdf/f54dg00_v3r2.pdf> |
| SC19-3620-70 | *z/OS ISPF Dialog Tag Language Guide and Reference* | `f54dt00_v3r2.pdf` | <https://www.ibm.com/docs/en/SSLTBW_3.2.0/pdf/f54dt00_v3r2.pdf> |
| SC19-3626-70 | *z/OS ISPF Services Guide* | `f54sg00_v3r2.pdf` | <https://www.ibm.com/docs/en/SSLTBW_3.2.0/pdf/f54sg00_v3r2.pdf> |
| SC19-3627-70 | *z/OS ISPF User's Guide Vol I* | `f54ug00_v3r2.pdf` | <https://www.ibm.com/docs/en/SSLTBW_3.2.0/pdf/f54ug00_v3r2.pdf> |
| SC19-3628-70 | *z/OS ISPF User's Guide Vol II* | `f54u200_v3r2.pdf` | <https://www.ibm.com/docs/en/SSLTBW_3.2.0/pdf/f54u200_v3r2.pdf> |
| GC19-3623-70 | *z/OS ISPF Planning and Customizing* | `f54pc00_v3r2.pdf` | <https://www.ibm.com/docs/en/SSLTBW_3.2.0/pdf/f54pc00_v3r2.pdf> |

### Shared, and the data formats

| FORM | Title | Local | URL |
|---|---|---|---|
| SC23-6864-70 | *z/OS DFSMSdfp Utilities* (IEBUPDTE, `SEQFLD`) | `idau100_v3r2.pdf` | <https://www.ibm.com/docs/en/SSLTBW_3.2.0/pdf/idau100_v3r2.pdf> |

### Wylbur

**Nothing.** No SuperWylbur manual is on this machine, in the catalogue or
out of it, and the Wylbur specification says what it rests on instead. This
row exists so that the absence is recorded rather than assumed: the project
is clean-room, so a manual is wanted and vendor source code is not.

## How to add to this file

A manual joins the table when the project first cites it, in the same change
as the citation, with its URL checked. For a z/OS one the URL is mechanical --
`https://www.ibm.com/docs/en/SSLTBW_3.2.0/pdf/` followed by the catalogue's own
file name -- and for anything else it is the address the file was fetched
from, which `PROVENANCE.md` beside the copy records. A manual that cannot be
reached online is listed with its local path and that fact.
