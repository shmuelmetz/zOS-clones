# DCF

A document processor for IBM SCRIPT/DCF documents and the tag languages
built on them (the GML Starter Set, BookMaster), with Unicode inside and
text, PDF, DocBook and Markdown output. Specification only; no code yet.

The specifications say what can be observed from outside the program and
nothing else: [document-processor.md](document-processor.md) for the processor
itself, [script-command.md](script-command.md) for `pscript`, the command that
runs it -- its parameters and its environment variables -- and
[device-description.md](device-description.md) for the logical devices it
formats for, with the descriptions themselves in
[devices/](devices/README.md). [renderer-text.md](renderer-text.md)
specifies the text output, which is the first of the four formats and the one
the others are compared against. [macros.md](macros.md) specifies the macro
mechanism -- the first part of the program's step 1 -- from the *SCRIPT/VS
Text Programmer's Guide* chapter that defines it.

[src/](src/devices.ads) holds the code there is (`make dcf`):

  * `devices.ads` and its body read a device description and hold it to
    section 4 of the specification, through a chain of libraries, and answer
    the formatter's questions typed -- a size and a unit, a count, a boolean,
    a list of fonts (design.md section 4.1). `devcheck` is the command that
    reports what it finds.
  * `dcf_settings.ads` and its body are the four channels a setting may come
    from, each setting carrying the channel that set it
    ([script-command.md](script-command.md) sections 4 and 5), and the
    library chain per role (section 2).
  * `font_metrics.ads` and its body are how wide a run of text is and how far
    a font reaches above and below the line (design.md section 4.2) --
    without which composition could only count characters, and the only
    renderer the design could carry was a monopitch one. `fontcheck` reports
    what the `fonts` chain holds; [fonts/](fonts/README.md) is what is
    shipped.
  * `dcf_messages.ads` and its body are what a message carries, where
    messages go, and the exit status a run ends with (section 6 and section
    7). `tests/t_messages.adb` makes the sequence of reports itself and asks
    the package what it did, since the rules are about a sequence and the
    formatter that will make one does not exist yet. It replaced `msgcheck`,
    a command that existed only to make that sequence for a test to read back
    (framework.md section 8, rule 13).
  * `dcf_symbols.ads` and its body are the Symbols component: what a document
    sets with `.SE`, the characters the processor supplies in the `$`
    namespace a document cannot take, and `&$U'05D0'`. Values are characters,
    so a length counts characters (design.md sections 1.2.2 and 2.4). A
    character by its Unicode name is specified and refuses with the reason:
    that lookup is ICU4C's (framework.md section 3.1) and nothing binds it
    yet.
  * `dcf_definitions.ads` and its body are the Definitions component: a macro
    is a named sequence of input lines, held as written, numbered by the
    subscript that decides the order they run in, under a name of at most ten
    characters matched case-blind ([macros.md](macros.md)).
  * `pscript.adb` is the command. It reads the channels in their order and
    settles every setting -- the message channel first, because a complaint
    about option two has nowhere to go if option five says where messages
    live. `--show-settings` reports what was settled and from where, and
    `--options` the documented defaults. Its own refusals are messages, with
    identifiers, written where `messages=` says. The formatter it
    would call is not written, so naming a document is told so plainly and
    the exit status is 3 -- rule 0e: a command that cannot do what it was
    asked changes nothing and says so.

[tests/](tests/) holds the test programs, which call these packages rather
than running the commands and reading their output back (framework.md section
8, rule 13); `make dcf` builds them, and `tests/run-tests.rex` runs them
beside the ooRexx suites, which now test only what belongs to a command: how
a chain is written on a command line, where a diagnostic goes, an exit
status.

Everything else here is still specification.

[design.md](design.md) is how this implementation meets them: the workspace
that holds a run, how text and direction are held, and what the parts are.
The dependency runs one way, so a specification never cites it
(framework.md section 8.2).

[framework.md](../framework.md) has what the three projects share.
