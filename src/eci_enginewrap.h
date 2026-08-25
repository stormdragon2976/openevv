#ifndef ECI_ENGINEWRAP_H
#define ECI_ENGINEWRAP_H

#include <stdint.h>

typedef struct EngineWrapper EngineWrapper;

void ew_set_sample_rate(EngineWrapper *engine, int32_t rate);

#endif
