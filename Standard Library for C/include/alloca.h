#ifndef _STELLALIB_C_ALLOCA_H
#define _STELLALIB_C_ALLOCA_H

#include <stddef.h>

#define alloca(size) __builtin_alloca(size)

#endif
