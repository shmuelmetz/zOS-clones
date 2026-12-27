# SCRIPT/GML document processor

Reorganized by Claude (Opus 5.5), 13 December 2026, from the ChatGPT priming
document, revision 2 (12 December). Shared matters (code pages, languages,
collaborators, license, AI-written code) are in [framework.md](../framework.md).
**Added** and **Changed** mark what differs from the original.

## 1. Purpose

Process IBM SCRIPT/DCF documents and the tag languages built on them, with
Unicode inside and several output formats. It is a document processor, not a
SCRIPT-to-Markdown converter.

## 2. Input

| Layer | Reference |
|---|---|
| DCF control words (SCRIPT/VS Release 4.0) | SH35-0070-07 |
| DCF user-defined tags and macros | SH35-0069-06 |
| GML Starter Set | SH20-9187-06 |
| BookMaster | Manual needed |
| BookManager BUILD | Manual needed |
| **Added:** SCRIPT Mathematical Formula Formatter | S544-3306-00 |
| **Added:** double-byte feature | S544-3795-01 |
| **Added, later and optional:** Waterloo SCRIPT, a separate dialect | Manuals of 1979 and 1983 |

**IBM DCF comes first.**

These are related but not identical. Compatibility is explicit, never
approximate, and existing documents are a design constraint.

**Tags** are defined with native control words, as in DCF, and there is no
second tag-definition language. Each standard tag set ships as a library of
such definitions.

**Added:** the dialect is an explicit option, never guessed.

**Added:** facilities the original didn't list, from the control-word reference:

- symbols and substitution (`.SE`, `.SU`, `.DV`)
- macros and libraries (`.DM`, `.EM`, `.MS`, `.LY`)
- conditions and branching (`.IF`, `.TH`, `.EL`, `.AN`, `.OR`, `.GO`, `.CS`)
- imbedded and written files (`.IM`, `.AP`, `.DD`, `.WF`)
- more than one formatting pass
- contents, index, footnotes, floats, keeps, columns, tables, rules, revision
  codes
- hyphenation and spelling
- SCRIPT command options such as `PROFILE`, `SYSVAR`, `FPASSES` and `DEVICE`
- `.SY`, which runs system commands: off unless the user turns it on

**Added:** right-to-left text, which Shmuel Metz designed for Waterloo SCRIPT in
1975-76. With Unicode, its direction control words are still accepted, but new
documents need fewer of them:

| Control word | With Unicode |
|---|---|
| `.TD` text direction | Mostly automatic; kept for old documents and exceptions |
| `.JD` justify direction | Still needed, as the base direction |
| `.ID` input direction | Only for old files stored in visual order |
| `.DR`, `REVERSE` output direction | Only for devices that can't reorder text; page and column order still need a setting |

**Added:** a way to isolate a phrase, such as a part number inside Hebrew text.

## 3. Characters

- Unicode internally. Input and output code pages are chosen independently.
- Character references by code point (`U+00DF`) or by name (`LATIN SMALL LETTER
  SHARP S`), case-insensitive.
- NFC, NFD, NFKC and NFKD are available. **Changed:** none is applied unless
  asked for. The original called NFC a reasonable default for interchange, but
  also asked for the source to be preserved, and NFC can change pointed Hebrew.
- Tag names and identifiers are never normalized silently, and the rules for
  matching them are stated.
- The Unicode version used for names and normalization is documented.

## 4. Design

    source -> decode -> control words <-> tags
                              |
                       document model
                              |
             text | PDF | DocBook | Markdown

- **Changed:** the original put tag processing after control words. In DCF a tag
  runs a macro made of control words, so the two call each other.
- The document model holds structure and meaning, device-dependent instructions
  (marked as such) and source positions. It is not DocBook.
- Choices that depend on the output format stay in that format's module.
- What a format can't express is reported, not dropped.
- **Workspace.** The processor needs an internal workspace -- symbols, macro
  text, pending output, the state of a page. It is not assumed to be the
  editors' workspace: "it is not clear that there is much overlap with what
  the editors require" (Shmuel, 27 December 2026). The requirement is written
  here, on its own, and framework.md section 4.2 compares it with theirs
  afterwards. Libraries this reads come from the shared PDS simulation
  (framework.md section 4.1) if it is written, since a macro library is a PDS.

**The main problem (added).** Control words describe layout; tags describe
meaning. Once a heading tag's macro has run, only spacing and fonts are left. So
the model must record the tag before expanding it, and user-defined tags need a
way to say what they mean. Text and PDF can work from layout alone; DocBook and
Markdown can't.

## 5. Output

| Format | Notes |
|---|---|
| Text | Do this first: it is the easiest to compare with real output |
| PDF | Use an existing library |
| DocBook XML | Target 5.2, the current standard; validate against its schema |
| Markdown | Loses the most. **Added:** say which Markdown |

DocBook 5.2 dates from February 2024, and the project released 5.2.1 in March
2026.

DocBook *input* is deferred until the model is mature: 5.x XML first, with 4.x
and SGML considered separately. It must not shape the design.

## 6. Testing (added)

- **Decided:** output is checked by eye (IEBIBALL). Once a result has been
  accepted, save it, so that later changes can be compared with it by program.
- For IBM DCF, compare with the samples printed in the manuals and with any real
  output that turns up.
- Waterloo SCRIPT 3.2 runs under z390. It can check only behavior that
  the manuals show to be the same in both. Its source is not to be used in
  writing the code, under the clean-room rule in [framework.md](../framework.md).

## 7. Phases

1. DCF control words, symbols and macros; text output
2. Tags: user-defined, then GML Starter Set, then BookMaster
3. PDF
4. DocBook and Markdown
5. BookManager BUILD, formulas, double-byte, and perhaps Waterloo SCRIPT

## 8. Open questions

1. How close must the output be: the same structure, line breaks or page breaks?
2. Wanted: BookMaster and BookManager BUILD manuals, and documents to test with.
3. The original says there is no need for "7-bit ASCII or ISCII". ISCII is the
   Indian script standard: is that what was meant?
4. Is AFP output needed, or is PDF enough?
