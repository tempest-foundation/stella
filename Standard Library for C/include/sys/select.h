#ifndef _STELLALIB_C_SYS_SELECT_H
#define _STELLALIB_C_SYS_SELECT_H

#include <sys/time.h>

#define FD_SETSIZE 1024

typedef struct {
	unsigned long fds_bits[FD_SETSIZE / (8 * sizeof(unsigned long))];
} fd_set;

#define FD_ZERO(s) do { \
	for (unsigned long __i = 0; __i < sizeof((s)->fds_bits) / sizeof(unsigned long); __i++) \
		(s)->fds_bits[__i] = 0; \
} while (0)
#define FD_SET(d, s)   ((s)->fds_bits[(d) / (8 * sizeof(unsigned long))] |= (1UL << ((d) % (8 * sizeof(unsigned long)))))
#define FD_CLR(d, s)   ((s)->fds_bits[(d) / (8 * sizeof(unsigned long))] &= ~(1UL << ((d) % (8 * sizeof(unsigned long)))))
#define FD_ISSET(d, s) (((s)->fds_bits[(d) / (8 * sizeof(unsigned long))] & (1UL << ((d) % (8 * sizeof(unsigned long))))) != 0)

struct timespec;

#ifdef __cplusplus
extern "C" {
#endif

int pselect(int nfds, fd_set *restrict readfds, fd_set *restrict writefds,
	fd_set *restrict exceptfds, const struct timespec *restrict timeout,
	const void *restrict sigmask);

#ifdef __cplusplus
}
#endif

#endif
