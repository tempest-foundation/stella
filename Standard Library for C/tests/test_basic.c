#include <arpa/inet.h>
#include <complex.h>
#include <ctype.h>
#include <errno.h>
#include <fcntl.h>
#include <fenv.h>
#include <fnmatch.h>
#include <inttypes.h>
#include <libgen.h>
#include <math.h>
#include <poll.h>
#include <sched.h>
#include <search.h>
#include <stdbit.h>
#include <stdbool.h>
#include <stddef.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <strings.h>
#include <sys/mman.h>
#include <sys/random.h>
#include <sys/resource.h>
#include <sys/stat.h>
#include <sys/statvfs.h>
#include <sys/time.h>
#include <sys/utsname.h>
#include <time.h>
#include <unistd.h>
#include <wchar.h>
#include <wctype.h>

static int cmp_ints(const void *a, const void *b) {
	int ia = *(const int *)a;
	int ib = *(const int *)b;
	return (ia > ib) - (ia < ib);
}

static int g_idx = 0;

static int check(bool cond) {
	g_idx++;
	if (!cond) {
		putchar('F');
		putchar('0' + (g_idx / 10));
		putchar('0' + (g_idx % 10));
		putchar('\n');
		return 1;
	}
	return 0;
}

int main(void) {
	int fails = 0;

	/* ctype.h */
	fails += check(isalpha('A') != 0);
	fails += check(isalpha('z') != 0);
	fails += check(isalpha('0') == 0);
	fails += check(isdigit('7') != 0);
	fails += check(isxdigit('f') != 0);
	fails += check(isspace(' ') != 0);
	fails += check(tolower('Z') == 'z');
	fails += check(toupper('a') == 'A');

	/* string.h */
	char buf[32];
	memset(buf, 0, sizeof(buf));
	strcpy(buf, "Stella");
	strcat(buf, "-C");
	fails += check(strlen(buf) == 8);
	fails += check(strcmp(buf, "Stella-C") == 0);
	fails += check(strncmp(buf, "Stella", 6) == 0);
	fails += check(strchr(buf, '-') == buf + 6);
	fails += check(strchr(buf, '!') == NULL);
	fails += check(strrchr(buf, 'l') == buf + 4);
	fails += check(strrchr(buf, '!') == NULL);
	fails += check(strstr(buf, "la-C") == buf + 4);
	fails += check(strstr(buf, "missing") == NULL);

	char copy_buf[16];
	memcpy(copy_buf, "ABCDEFGH", 9);
	memmove(copy_buf + 2, copy_buf, 4);
	fails += check(memcmp(copy_buf, "ABABCDGH", 8) == 0);
	fails += check(memchr(copy_buf, 'D', 8) == copy_buf + 5);
	fails += check(memchr(copy_buf, 'D', 0) == NULL);
	fails += check(memchr(copy_buf, 'Z', 8) == NULL);

	/* stdlib.h */
	fails += check(abs(-42) == 42);
	fails += check(labs(-123456L) == 123456L);
	fails += check(atoi("  -2026") == -2026);
	fails += check(atol("+987654") == 987654L);

	free(NULL);
	void *fresh = realloc(NULL, 16);
	fails += check(fresh != NULL);
	free(fresh);

	errno = 0;
	fails += check(malloc((size_t)-1) == NULL && errno == ENOMEM);
	errno = 0;
	fails += check(calloc((size_t)-1, 2) == NULL && errno == ENOMEM);

	char *dyn = (char *)malloc(32);
	fails += check(dyn != NULL);
	if (dyn != NULL) {
		strcpy(dyn, "heap");
		dyn = (char *)realloc(dyn, 64);
		fails += check(dyn != NULL && strcmp(dyn, "heap") == 0);
		free(dyn);
	}

	int *zeroed = (int *)calloc(4, sizeof(int));
	fails += check(zeroed != NULL);
	if (zeroed != NULL) {
		fails += check(zeroed[0] == 0 && zeroed[3] == 0);
		free(zeroed);
	}

	/* math.h */
	fails += check(fabs(-3.5) == 3.5);
	fails += check(sqrt(16.0) == 4.0);
	fails += check(floor(3.9) == 3.0);
	fails += check(ceil(3.1) == 4.0);
	fails += check(pow(2.0, 10.0) == 1024.0);
	fails += check(fabs(sin(0.0)) < 1e-12);
	fails += check(fabs(cos(0.0) - 1.0) < 1e-12);
	fails += check(fabs(exp(0.0) - 1.0) < 1e-12);
	fails += check(fabs(log(1.0)) < 1e-12);
	fails += check(fabs(fmod(5.5, 2.0) - 1.5) < 1e-12);
	fails += check(fabs(remainder(5.5, 2.0) - (-0.5)) < 1e-12);

	/* errno.h & unistd.h & stdio.h */
	errno = 0;
	fails += check(close(-1) == -1 && errno == EBADF);

	/* new string.h functions */
	char sbuf[32];
	char *endp = stpcpy(sbuf, "hello");
	fails += check(endp == sbuf + 5 && strcmp(sbuf, "hello") == 0);
	memset(sbuf, 'X', 10);
	char *np = stpncpy(sbuf, "ab", 5);
	fails += check(np == sbuf + 2 && sbuf[2] == '\0' && sbuf[4] == '\0');
	strcpy(sbuf, "foo");
	strncat(sbuf, "barbaz", 3);
	fails += check(strcmp(sbuf, "foobar") == 0);
	fails += check(strnlen_s(NULL, 10) == 0);
	fails += check(strnlen_s("abcde", 3) == 3);
	fails += check(strspn("aaabbc", "ab") == 5);
	fails += check(strcspn("hello, world", ", !") == 5);
	fails += check(strpbrk("abcdef", "xd") != NULL && *strpbrk("abcdef", "xd") == 'd');
	fails += check(strpbrk("abcdef", "xyz") == NULL);

	char tokbuf[] = ",,one,two,,three,";
	char *save = NULL;
	char *t1 = strtok_r(tokbuf, ",", &save);
	char *t2 = strtok_r(NULL, ",", &save);
	char *t3 = strtok_r(NULL, ",", &save);
	char *t4 = strtok_r(NULL, ",", &save);
	fails += check(t1 != NULL && strcmp(t1, "one") == 0);
	fails += check(t2 != NULL && strcmp(t2, "two") == 0);
	fails += check(t3 != NULL && strcmp(t3, "three") == 0);
	fails += check(t4 == NULL);

	char tokbuf2[] = "a:b";
	fails += check(strcmp(strtok(tokbuf2, ":"), "a") == 0);
	fails += check(strcmp(strtok(NULL, ":"), "b") == 0);
	fails += check(strtok(NULL, ":") == NULL);

	char mbuf[16];
	void *mp = mempcpy(mbuf, "1234", 4);
	fails += check(mp == mbuf + 4 && memcmp(mbuf, "1234", 4) == 0);
	void *mc = memccpy(mbuf, "ab:cd", ':', 5);
	fails += check(mc == mbuf + 3 && memcmp(mbuf, "ab:", 3) == 0);
	fails += check(memccpy(mbuf, "abcd", 'z', 4) == NULL);
	memset_explicit(mbuf, 0x5a, 4);
	fails += check((unsigned char)mbuf[0] == 0x5a && (unsigned char)mbuf[3] == 0x5a);

	/* new stdlib.h & inttypes.h functions */
	fails += check(atoll(" -9223372036854775800") == -9223372036854775800LL);
	div_t dv = div(17, 5);
	fails += check(dv.quot == 3 && dv.rem == 2);
	ldiv_t ldv = ldiv(-17L, 5L);
	fails += check(ldv.quot == -3L && ldv.rem == -2L);
	lldiv_t lldv = lldiv(1000000000007LL, 1000000000000LL);
	fails += check(lldv.quot == 1LL && lldv.rem == 7LL);
	fails += check(imaxabs(-9876543210LL) == 9876543210LL);
	imaxdiv_t imdv = imaxdiv(23, 4);
	fails += check(imdv.quot == 5 && imdv.rem == 3);

	/* strings.h */
	fails += check(ffs(0) == 0 && ffs(1) == 1 && ffs(0x80) == 8);
	fails += check(ffsl(0L) == 0 && ffsl(1L << 40) == 41);
	fails += check(ffsll(0LL) == 0 && ffsll(1LL << 63) == 64);
	fails += check(strcasecmp("Hello", "hELLO") == 0);
	fails += check(strcasecmp("abc", "abd") < 0);
	fails += check(strncasecmp("AbCdEf", "aBcXyz", 3) == 0);

	/* libgen.h */
	char p1[] = "/usr/local/bin/";
	fails += check(strcmp(basename(p1), "bin") == 0);
	char p2[] = "/usr/local/bin/";
	fails += check(strcmp(dirname(p2), "/usr/local") == 0);
	char p3[] = "///";
	fails += check(strcmp(basename(p3), "/") == 0);
	char p4[] = "///";
	fails += check(strcmp(dirname(p4), "/") == 0);
	char p5[] = "file";
	fails += check(strcmp(dirname(p5), ".") == 0);
	fails += check(strcmp(basename(NULL), ".") == 0);
	fails += check(strcmp(dirname(""), ".") == 0);

	/* stdbit.h */
	fails += check(stdc_leading_zeros((unsigned char)0) == 8);
	fails += check(stdc_leading_zeros((unsigned char)0x0f) == 4);
	fails += check(stdc_leading_ones((unsigned char)0xf0) == 4);
	fails += check(stdc_trailing_zeros((unsigned short)0) == 16);
	fails += check(stdc_trailing_zeros((unsigned short)0x0040) == 6);
	fails += check(stdc_trailing_ones((unsigned short)0x000f) == 4);
	fails += check(stdc_first_leading_one((unsigned int)0) == 0);
	fails += check(stdc_first_leading_one((unsigned int)0x80000000U) == 1);
	fails += check(stdc_first_leading_zero((unsigned int)0xffffffffU) == 0);
	fails += check(stdc_first_leading_zero((unsigned int)0x7fffffffU) == 1);
	fails += check(stdc_first_trailing_one(0UL) == 0);
	fails += check(stdc_first_trailing_one(8UL) == 4);
	fails += check(stdc_first_trailing_zero(~0ULL) == 0);
	fails += check(stdc_first_trailing_zero(~4ULL) == 3);
	fails += check(stdc_count_ones(0x5555U) == 8);
	fails += check(stdc_count_zeros((unsigned char)0x55) == 4);
	fails += check(stdc_has_single_bit(16ULL) == true);
	fails += check(stdc_has_single_bit(0ULL) == false);
	fails += check(stdc_has_single_bit(12U) == false);
	fails += check(stdc_bit_width(0U) == 0 && stdc_bit_width(9U) == 4);
	fails += check(stdc_bit_floor(0U) == 0 && stdc_bit_floor(15U) == 8);
	fails += check(stdc_bit_ceil(0U) == 1 && stdc_bit_ceil(9U) == 16);
	fails += check(stdc_bit_ceil((unsigned char)200) == 0);

	/* new string.h: strdup, strndup, strcoll, strxfrm, strerror, strsignal */
	char *dup1 = strdup("stella");
	fails += check(dup1 != NULL && strcmp(dup1, "stella") == 0);
	free(dup1);
	char *dup2 = strndup("stella-c", 6);
	fails += check(dup2 != NULL && strcmp(dup2, "stella") == 0);
	free(dup2);
	fails += check(strcoll("abc", "abc") == 0 && strcoll("abc", "abd") < 0);
	char xf[16];
	fails += check(strxfrm(xf, "hello", sizeof(xf)) == 5 && strcmp(xf, "hello") == 0);
	fails += check(strxfrm(NULL, "hello", 0) == 5);
	fails += check(strcmp(strerror(ENOMEM), "Cannot allocate memory") == 0);
	fails += check(strcmp(strsignal(11), "Segmentation fault") == 0);

	/* new math.h */
	fails += check(fabsf(asinf(0.0f)) < 1e-6f);
	fails += check(fabsf(acosf(1.0f)) < 1e-6f);
	fails += check(fabsf(atanf(0.0f)) < 1e-6f);
	fails += check(fabsf(atan2f(0.0f, 1.0f)) < 1e-6f);
	fails += check(fabsf(sinhf(0.0f)) < 1e-6f);
	fails += check(fabsf(coshf(0.0f) - 1.0f) < 1e-6f);
	fails += check(fabsf(tanhf(0.0f)) < 1e-6f);
	fails += check(fabsf(expf(0.0f) - 1.0f) < 1e-6f);
	fails += check(fabsf(exp2f(3.0f) - 8.0f) < 1e-5f);
	fails += check(fabsf(expm1f(0.0f)) < 1e-6f);
	fails += check(fabsf(logf(1.0f)) < 1e-6f);
	fails += check(fabsf(log2f(8.0f) - 3.0f) < 1e-5f);
	fails += check(fabsf(log10f(100.0f) - 2.0f) < 1e-5f);
	fails += check(fabsf(log1pf(0.0f)) < 1e-6f);
	fails += check(fabsf(remainderf(5.5f, 2.0f) - (-0.5f)) < 1e-6f);
	fails += check(copysign(3.5, -1.0) == -3.5);
	fails += check(copysignf(-2.5f, 1.0f) == 2.5f);
	double qn = nan("");
	float qnf = nanf("");
	fails += check(qn != qn && qnf != qnf);
	fails += check(fmax(2.0, 5.0) == 5.0 && fmax(2.0, qn) == 2.0);
	fails += check(fmaxf(2.0f, 5.0f) == 5.0f && fmaxf(qnf, 3.0f) == 3.0f);
	fails += check(fmin(2.0, 5.0) == 2.0 && fmin(2.0, qn) == 2.0);
	fails += check(fminf(2.0f, 5.0f) == 2.0f && fminf(qnf, 3.0f) == 3.0f);
	fails += check(fdim(5.0, 2.0) == 3.0 && fdim(2.0, 5.0) == 0.0);
	fails += check(fdimf(5.0f, 2.0f) == 3.0f && fdimf(2.0f, 5.0f) == 0.0f);

	/* Phase 1: wctype.h + wchar.h */
	fails += check(iswalnum(L'A') && iswalpha(L'z') && !iswdigit(L'z'));
	fails += check(towlower(L'Q') == L'q' && towupper(L'm') == L'M');
	fails += check(iswctype(L'7', wctype("digit")) != 0);
	wchar_t wbuf[16];
	wcscpy(wbuf, L"hello");
	fails += check(wcslen(wbuf) == 5 && wcscmp(wbuf, L"hello") == 0);
	fails += check(btowc('A') == L'A' && wctob(L'A') == 'A');
	fails += check(wcstol(L"-42", NULL, 10) == -42);

	/* Phase 2: stdlib.h + inttypes.h */
	fails += check(strtol("  -123", NULL, 10) == -123);
	fails += check(strtoul("0xff", NULL, 0) == 255);
	fails += check(fabs(strtod("3.25", NULL) - 3.25) < 1e-9);
	fails += check(strtoimax("99", NULL, 10) == 99);
	fails += check(strtoumax("42", NULL, 10) == 42);
	int arr[4] = { 4, 1, 3, 2 };
	qsort(arr, 4, sizeof(int), cmp_ints);
	int key = 3;
	int *found = (int *)bsearch(&key, arr, 4, sizeof(int), cmp_ints);
	fails += check(arr[0] == 1 && arr[3] == 4 && found != NULL && *found == 3);
	void *amem = NULL;
	fails += check(posix_memalign(&amem, 64, 128) == 0 && amem != NULL);
	fails += check(memalignment(amem) >= 64);
	free(amem);
	srand(12345);
	int r1 = rand();
	srand(12345);
	fails += check(r1 == rand());

	/* Phase 3: C23 math.h */
	fails += check(fmaximum(2.0, 5.0) == 5.0 && fminimum(2.0, 5.0) == 2.0);
	double mx = 1.0, my = 2.0;
	fails += check(totalorder(&mx, &my) != 0);
	int exp_out = 0;
	fails += check(frexp(8.0, &exp_out) == 0.5 && exp_out == 4);
	fails += check(ldexp(0.5, 4) == 8.0);
	double ip = 0.0;
	fails += check(fabs(modf(3.25, &ip) - 0.25) < 1e-9 && ip == 3.0);
	fails += check(ilogb(8.0) == 3 && fabs(fma(2.0, 3.0, 4.0) - 10.0) < 1e-9);
	fails += check(fabsf(erff(0.0f)) < 1e-6f && fabs(lgamma(1.0)) < 1e-6);
	fails += check(roundeven(2.5) == 2.0 && roundeven(3.5) == 4.0);
	fails += check((double)fabsf16((_Float16)-2.5) == 2.5);
	fails += check(fabs((double)sqrtf16((_Float16)9.0) - 3.0) < 1e-2);

	/* Phase 4: complex.h */
	double _Complex z = 3.0 + 4.0 * I;
	fails += check(creal(z) == 3.0 && cimag(z) == 4.0);
	fails += check(fabs(cabs(z) - 5.0) < 1e-9);
	double _Complex cz = conj(z);
	fails += check(creal(cz) == 3.0 && cimag(cz) == -4.0);
	float _Complex zf = 3.0f + 4.0f * I;
	fails += check(crealf(zf) == 3.0f && cimagf(zf) == 4.0f && fabs(cabsf(zf) - 5.0f) < 1e-6);

	/* Phase 6: fenv.h, search.h, arpa/inet.h, fnmatch.h, POSIX */
	feclearexcept(FE_ALL_EXCEPT);
	feraiseexcept(FE_DIVBYZERO);
	fails += check(fetestexcept(FE_DIVBYZERO) == FE_DIVBYZERO);
	fails += check(fesetround(FE_TOWARDZERO) == 0 && fegetround() == FE_TOWARDZERO);
	fesetround(FE_TONEAREST);

	struct qelem q1 = { NULL, NULL }, q2 = { NULL, NULL };
	insque(&q2, &q1);
	fails += check(q1.q_forw == &q2 && q2.q_back == &q1);
	remque(&q2);
	fails += check(q1.q_forw == NULL);

	void *tree = NULL;
	int k1 = 10, k2 = 20;
	tsearch(&k1, &tree, cmp_ints);
	tsearch(&k2, &tree, cmp_ints);
	fails += check(tfind(&k2, &tree, cmp_ints) != NULL);
	tdelete(&k2, &tree, cmp_ints);
	fails += check(tfind(&k2, &tree, cmp_ints) == NULL);

	unsigned char ip4[4];
	char ipbuf[INET_ADDRSTRLEN];
	fails += check(inet_pton(AF_INET, "127.0.0.1", ip4) == 1);
	fails += check(inet_ntop(AF_INET, ip4, ipbuf, sizeof(ipbuf)) != NULL);
	fails += check(strcmp(ipbuf, "127.0.0.1") == 0);
	fails += check(fnmatch("*.sl", "main.sl", 0) == 0 && fnmatch("*.sl", "main.c", 0) == FNM_NOMATCH);

	fails += check(getpid() > 0 && getppid() > 0);
	unsigned char ent[16];
	fails += check(getentropy(ent, sizeof(ent)) == 0);
	struct utsname uts;
	fails += check(uname(&uts) == 0 && strlen(uts.sysname) > 0);
	struct timeval tv;
	fails += check(gettimeofday(&tv, NULL) == 0 && tv.tv_sec > 0);

	/* stdio.h */
	char fmt_buf[64];
	int sn = snprintf(fmt_buf, sizeof(fmt_buf), "%s=%d:%x", "val", -42, 0xab);
	fails += check(sn == 10 && strcmp(fmt_buf, "val=-42:ab") == 0);
	int si = 0;
	unsigned int sx = 0;
	char sword[16];
	fails += check(sscanf("hello 123 ff", "%15s %d %x", sword, &si, &sx) == 3);
	fails += check(strcmp(sword, "hello") == 0 && si == 123 && sx == 255);

	char mem_backing[32];
	FILE *mf = fmemopen(mem_backing, sizeof(mem_backing), "w+");
	fails += check(mf != NULL);
	if (mf != NULL) {
		fails += check(fputs("abc\n", mf) >= 0);
		rewind(mf);
		char line[16];
		fails += check(fgets(line, sizeof(line), mf) != NULL && strcmp(line, "abc\n") == 0);
		fails += check(fclose(mf) == 0);
	}
	FILE *tf = tmpfile();
	fails += check(tf != NULL);
	if (tf != NULL) {
		const char *msg = "hello";
		fails += check(fwrite(msg, 1, 5, tf) == 5);
		fails += check(ftell(tf) == 5);
		rewind(tf);
		char rbuf[8] = { 0 };
		fails += check(fread(rbuf, 1, 5, tf) == 5 && strcmp(rbuf, "hello") == 0);
		fails += check(fclose(tf) == 0);
	}

	/* fcntl.h, sys/stat.h, sys/mman.h, sys/resource.h, sys/statvfs.h, poll.h, sched.h */
	struct stat st;
	fails += check(stat("/tmp", &st) == 0 && S_ISDIR(st.st_mode));
	struct statvfs svfs;
	fails += check(statvfs("/tmp", &svfs) == 0 && svfs.f_bsize > 0);
	void *mm = mmap(NULL, 4096, PROT_READ | PROT_WRITE, MAP_PRIVATE | MAP_ANONYMOUS, -1, 0);
	fails += check(mm != MAP_FAILED);
	if (mm != MAP_FAILED) {
		((unsigned char *)mm)[0] = 77;
		fails += check(munmap(mm, 4096) == 0);
	}
	struct rlimit rl;
	fails += check(getrlimit(RLIMIT_NOFILE, &rl) == 0 && rl.rlim_cur > 0);
	fails += check(sched_yield() == 0 && sched_get_priority_max(SCHED_FIFO) > 0);
	fails += check(poll(NULL, 0, 0) == 0);

	/* time.h */
	time_t now = time(NULL);
	fails += check(now > 1700000000L);
	struct tm gtm;
	time_t epoch = 1700000000L;
	fails += check(gmtime_r(&epoch, &gtm) != NULL && gtm.tm_year + 1900 == 2023);
	fails += check(timegm(&gtm) == epoch);
	char tstr[32];
	fails += check(strftime(tstr, sizeof(tstr), "%Y-%m-%d", &gtm) == 10);
	struct tm ptm = { 0 };
	fails += check(strptime(tstr, "%Y-%m-%d", &ptm) != NULL && ptm.tm_year == gtm.tm_year);

	puts("stellalib-c test_basic: ok");

	return fails;
}
