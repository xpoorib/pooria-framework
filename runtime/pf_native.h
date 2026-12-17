#ifndef PF_NATIVE_H
#define PF_NATIVE_H

#include "vm.h"

/* POORIA Framework host primitives. Application logic remains in POORIA;
 * these functions only provide OS, transport, persistence and crypto edges. */
const NativeEntry *pf_native_find(const char *name);

#endif
