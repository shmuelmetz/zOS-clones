# wylbur test suite

Each test is a program named `t-*.rex` in this directory, run by
[run-tests.rex](../run-tests.rex) as `make test-wylbur`. A test reports through
`check` from [testlib.cls](../testlib.cls) and says nothing else on standard
output.

Framework section 8, rule 4: a change arrives with its test, and a test that
fails is a bug until shown otherwise. Tests for Ada code call it through its C
interface, so a suite runs whether or not GNAT is installed; a test that needs
a build says so and is skipped with a message, never silently.
