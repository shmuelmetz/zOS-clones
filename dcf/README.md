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
the others are compared against.

[src/](src/devices.ads) holds the code there is: `devices.ads` and its body
read a device description and hold it to section 4 of the specification, and
`devcheck` is the command that reports what it finds (`make dcf`). Everything
else here is still specification.

[design.md](design.md) is how this implementation meets them: the workspace
that holds a run, how text and direction are held, and what the parts are.
The dependency runs one way, so a specification never cites it
(framework.md section 8.2).

[framework.md](../framework.md) has what the three projects share.
