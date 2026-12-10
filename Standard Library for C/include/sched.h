#ifndef _STELLALIB_C_SCHED_H
#define _STELLALIB_C_SCHED_H

#define SCHED_OTHER 0
#define SCHED_FIFO  1
#define SCHED_RR    2
#define SCHED_BATCH 3
#define SCHED_IDLE  5

typedef int pid_t;

struct sched_param {
	int sched_priority;
};

struct timespec;

#ifdef __cplusplus
extern "C" {
#endif

int sched_yield(void);
int sched_setscheduler(pid_t pid, int policy, const struct sched_param *param);
int sched_getscheduler(pid_t pid);
int sched_setparam(pid_t pid, const struct sched_param *param);
int sched_getparam(pid_t pid, struct sched_param *param);
int sched_get_priority_max(int policy);
int sched_get_priority_min(int policy);
int sched_rr_get_interval(pid_t pid, struct timespec *tp);

#ifdef __cplusplus
}
#endif

#endif
