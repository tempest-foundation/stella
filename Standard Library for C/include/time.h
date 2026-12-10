#ifndef _STELLALIB_C_TIME_H
#define _STELLALIB_C_TIME_H

#include <stddef.h>

typedef long time_t;
typedef long clock_t;
typedef int clockid_t;
typedef int pid_t;
typedef void *timer_t;

#define CLOCKS_PER_SEC ((clock_t)1000000L)

#define CLOCK_REALTIME           0
#define CLOCK_MONOTONIC          1
#define CLOCK_PROCESS_CPUTIME_ID 2
#define CLOCK_THREAD_CPUTIME_ID  3
#define CLOCK_MONOTONIC_RAW      4

#define TIMER_ABSTIME 1
#define TIME_UTC      1

#ifndef _STELLALIB_C_TIMESPEC_DEFINED
#define _STELLALIB_C_TIMESPEC_DEFINED
struct timespec {
	long tv_sec;
	long tv_nsec;
};
#endif

struct itimerspec {
	struct timespec it_interval;
	struct timespec it_value;
};

struct tm {
	int tm_sec;
	int tm_min;
	int tm_hour;
	int tm_mday;
	int tm_mon;
	int tm_year;
	int tm_wday;
	int tm_yday;
	int tm_isdst;
	long tm_gmtoff;
	const char *tm_zone;
};

struct sigevent;

#ifdef __cplusplus
extern "C" {
#endif

clock_t clock(void);
time_t time(time_t *tloc);
double difftime(time_t time1, time_t time0);
int timespec_get(struct timespec *ts, int base);
int nanosleep(const struct timespec *req, struct timespec *rem);

int clock_gettime(clockid_t clockid, struct timespec *tp);
int clock_settime(clockid_t clockid, const struct timespec *tp);
int clock_getres(clockid_t clockid, struct timespec *res);
int clock_nanosleep(clockid_t clockid, int flags, const struct timespec *request,
	struct timespec *remain);
int clock_getcpuclockid(pid_t pid, clockid_t *clock_id);

int timer_create(clockid_t clockid, struct sigevent *restrict sevp, timer_t *restrict timerid);
int timer_delete(timer_t timerid);
int timer_settime(timer_t timerid, int flags, const struct itimerspec *restrict new_value,
	struct itimerspec *restrict old_value);
int timer_gettime(timer_t timerid, struct itimerspec *curr_value);
int timer_getoverrun(timer_t timerid);

struct tm *gmtime_r(const time_t *restrict timep, struct tm *restrict result);
struct tm *gmtime(const time_t *timep);
struct tm *localtime_r(const time_t *restrict timep, struct tm *restrict result);
struct tm *localtime(const time_t *timep);
time_t timegm(struct tm *tm);
time_t mktime(struct tm *tm);

char *asctime_r(const struct tm *restrict tm, char *restrict buf);
char *asctime(const struct tm *tm);
char *ctime_r(const time_t *restrict timep, char *restrict buf);
char *ctime(const time_t *timep);

size_t strftime(char *restrict s, size_t max, const char *restrict format,
	const struct tm *restrict tm);
char *strptime(const char *restrict s, const char *restrict format, struct tm *restrict tm);

void tzset(void);

#ifdef __cplusplus
}
#endif

#endif
