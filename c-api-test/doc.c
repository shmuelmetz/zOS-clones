#include "oorexxapi.h"
size_t v1(RexxInstance *context) { return context->functions->InterpreterVersion(context); }
size_t v2(RexxThreadContext *context) { return context->instance->functions->InterpreterVersion(context->instance); }
