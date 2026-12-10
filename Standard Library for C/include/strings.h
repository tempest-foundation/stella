#ifndef _STELLALIB_C_STRINGS_H
#define _STELLALIB_C_STRINGS_H

#include <stddef.h>

#ifdef __cplusplus
extern "C" {
#endif

int ffs(int i);
int ffsl(long i);
int ffsll(long long i);
int strcasecmp(const char *s1, const char *s2);
int strncasecmp(const char *s1, const char *s2, size_t n);

#ifdef __cplusplus
}
#endif

#endif
