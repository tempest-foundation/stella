#ifndef _STELLALIB_C_ARPA_INET_H
#define _STELLALIB_C_ARPA_INET_H

#include <stddef.h>
#include <stdint.h>

#define AF_INET 2
#define AF_INET6 10
#define INADDR_NONE ((in_addr_t)0xffffffffU)
#define INET_ADDRSTRLEN 16
#define INET6_ADDRSTRLEN 46

typedef uint32_t in_addr_t;
typedef uint32_t socklen_t;

struct in_addr {
	in_addr_t s_addr;
};

#ifdef __cplusplus
extern "C" {
#endif

in_addr_t inet_addr(const char *cp);
char *inet_ntoa(struct in_addr in);
int inet_pton(int af, const char *restrict src, void *restrict dst);
const char *inet_ntop(int af, const void *restrict src, char *restrict dst, socklen_t size);

#ifdef __cplusplus
}
#endif

#endif
