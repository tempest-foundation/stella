#ifndef _STELLALIB_C_SYS_WAIT_H
#define _STELLALIB_C_SYS_WAIT_H

#include <stddef.h>

typedef int pid_t;
typedef unsigned int id_t;

typedef enum {
	P_ALL,
	P_PID,
	P_PGID
} idtype_t;

#define WNOHANG    1
#define WUNTRACED  2
#define WSTOPPED   2
#define WEXITED    4
#define WCONTINUED 8
#define WNOWAIT    0x01000000

#define WEXITSTATUS(s) (((s) & 0xff00) >> 8)
#define WTERMSIG(s)    ((s) & 0x7f)
#define WSTOPSIG(s)    WEXITSTATUS(s)
#define WIFEXITED(s)   (WTERMSIG(s) == 0)
#define WIFSTOPPED(s)  (((s) & 0xff) == 0x7f)
#define WIFSIGNALED(s) (((signed char)(((s) & 0x7f) + 1) >> 1) > 0)

struct rusage;

#ifdef __cplusplus
extern "C" {
#endif

pid_t wait(int *wstatus);
pid_t waitpid(pid_t pid, int *wstatus, int options);
pid_t wait4(pid_t pid, int *wstatus, int options, struct rusage *rusage);
int waitid(idtype_t idtype, id_t id, void *infop, int options);

#ifdef __cplusplus
}
#endif

#endif
