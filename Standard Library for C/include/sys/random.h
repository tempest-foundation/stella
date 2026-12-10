#ifndef _STELLALIB_C_SYS_RANDOM_H
#define _STELLALIB_C_SYS_RANDOM_H

#include <stddef.h>

#ifdef __cplusplus
extern "C" {
#endif

int getentropy(void *buffer, size_t length);

#ifdef __cplusplus
}
#endif

#endif
