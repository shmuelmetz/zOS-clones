#include "oorexxapi.h"
RexxRoutine1(RexxStringObject, hello, CSTRING, who)
{
    return context->threadContext->functions->NewStringFromAsciiz(context->threadContext, who);
}
RexxRoutineEntry fns[] = { REXX_TYPED_ROUTINE(hello, hello), REXX_LAST_ROUTINE() };
RexxPackageEntry pkg_package_entry = { STANDARD_PACKAGE_HEADER REXX_INTERPRETER_5_0_0, "c1", "1.0", NULL, NULL, fns, NULL };
OOREXX_GET_PACKAGE(pkg);
