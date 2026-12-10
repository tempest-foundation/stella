#ifndef _STELLALIB_C_SYS_TIME_H
#define _STELLALIB_C_SYS_TIME_H

#define ITIMER_REAL    0
#define ITIMER_VIRTUAL 1
#define ITIMER_PROF    2

struct timeval {
	long tv_sec;
	long tv_usec;
};

struct timezone {
	int tz_minuteswest;
	int tz_dsttime;
};

struct itimerval {
	struct timeval it_interval;
	struct timeval it_value;
};

#ifdef __cplusplus
extern "C" {
#endif

int gettimeofday(struct timeval *restrict tv, struct timezone *restrict tz);
int getitimer(int which, struct itimerval *curr_value);
int setitimer(int which, const struct itimerval *restrict new_value,
	struct itimerval *restrict old_value);
int utimes(const char *filename, const struct timeval times[2]);

#ifdef __cplusplus
}
#endif

#endif
