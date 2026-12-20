#include "oorexxapi.h"
/* In C the header types RexxCallContext and RexxThreadContext as pointers, so
   "RexxCallContext *" is declared as a pointer to a pointer, but the interpreter
   passes a pointer to the structure itself.  Cast before use. */
RexxRoutine1(RexxStringObject, hello, CSTRING, who)
{
    const struct RexxCallContext_ *c = (const struct RexxCallContext_ *)context;
    const struct RexxThreadContext_ *t = (const struct RexxThreadContext_ *)c->threadContext;
    return t->functions->NewStringFromAsciiz(c->threadContext, who);
}
RexxRoutineEntry fns[] = { REXX_TYPED_ROUTINE(hello, hello), REXX_LAST_ROUTINE() };
RexxPackageEntry pkg_package_entry = { STANDARD_PACKAGE_HEADER REXX_INTERPRETER_5_0_0, "c1", "1.0", NULL, NULL, fns, NULL };
OOREXX_GET_PACKAGE(pkg);
