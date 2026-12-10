#include <assert.h>
#include <dirent.h>
#include <locale.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/stat.h>
#include <sys/types.h>
#include <sys/wait.h>
#include <unistd.h>

static int g_idx = 0;

static int check(int cond) {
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

	/* stdint.h constant macros */
	fails += check(UINT64_C(0xfffffffff) == 0xfffffffffULL);
	fails += check(INT64_C(1234567890123) == 1234567890123LL);
	fails += check(UINT32_C(42) == 42U);
	fails += check(INT32_C(-42) == -42);
	fails += check(INTMAX_C(7) == 7);
	fails += check(UINTMAX_C(7) == 7U);

	/* sys/stat.h st_*time macros */
	struct stat st;
	memset(&st, 0, sizeof(st));
	st.st_atim.tv_sec = 10;
	st.st_mtim.tv_sec = 20;
	st.st_ctim.tv_sec = 30;
	fails += check(st.st_atime == 10);
	fails += check(st.st_mtime == 20);
	fails += check(st.st_ctime == 30);

	/* assert.h */
	assert(1 + 1 == 2);

	/* locale.h */
	const char *loc = setlocale(LC_ALL, NULL);
	fails += check(loc != NULL && strcmp(loc, "C") == 0);
	loc = setlocale(LC_NUMERIC, "C");
	fails += check(loc != NULL && strcmp(loc, "C") == 0);
	loc = setlocale(LC_ALL, "");
	fails += check(loc != NULL && strcmp(loc, "C") == 0);
	fails += check(setlocale(LC_ALL, "nonexistent_locale_xyz") == NULL);
	struct lconv *lc = localeconv();
	fails += check(lc != NULL && strcmp(lc->decimal_point, ".") == 0);

	/* stdlib.h getenv / putenv */
	fails += check(getenv(NULL) == NULL);
	fails += check(getenv("") == NULL);
	fails += check(getenv("A=B") == NULL);
	fails += check(putenv(NULL) == -1);
	static char bad_env[] = "=novar";
	fails += check(putenv(bad_env) == -1);

	static char kv1[] = "STELLA_TEST_VAR=hello";
	fails += check(putenv(kv1) == 0);
	const char *v1 = getenv("STELLA_TEST_VAR");
	fails += check(v1 != NULL && strcmp(v1, "hello") == 0);

	static char kv2[] = "STELLA_TEST_VAR=world";
	fails += check(putenv(kv2) == 0);
	const char *v2 = getenv("STELLA_TEST_VAR");
	fails += check(v2 != NULL && strcmp(v2, "world") == 0);

	static char kv_rm[] = "STELLA_TEST_VAR";
	fails += check(putenv(kv_rm) == 0);
	fails += check(getenv("STELLA_TEST_VAR") == NULL);

	/* unistd.h pipe / fork / usleep */
	fails += check(pipe(NULL) == -1);
	int pfd[2];
	fails += check(pipe(pfd) == 0);
	pid_t pid = fork();
	fails += check(pid >= 0);
	if (pid == 0) {
		close(pfd[0]);
		const char msg[2] = { 'o', 'k' };
		ssize_t nw = write(pfd[1], msg, 2);
		close(pfd[1]);
		_exit(nw == 2 ? 0 : 1);
	}
	close(pfd[1]);
	char rbuf[4] = { 0, 0, 0, 0 };
	ssize_t nr = read(pfd[0], rbuf, 2);
	close(pfd[0]);
	int status = 0;
	fails += check(waitpid(pid, &status, 0) == pid);
	fails += check(WIFEXITED(status) && WEXITSTATUS(status) == 0);
	fails += check(nr == 2 && rbuf[0] == 'o' && rbuf[1] == 'k');
	fails += check(usleep(1000) == 0);

	/* dirent.h */
	fails += check(opendir(NULL) == NULL);
	fails += check(opendir("/nonexistent_dir_xyz_stella") == NULL);
	DIR *d = opendir(".");
	fails += check(d != NULL);
	if (d != NULL) {
		fails += check(dirfd(d) >= 0);
		int saw_dot = 0;
		struct dirent *de;
		while ((de = readdir(d)) != NULL) {
			if (strcmp(de->d_name, ".") == 0) {
				saw_dot = 1;
				fails += check(de->d_type == DT_DIR);
			}
		}
		fails += check(saw_dot == 1);
		rewinddir(d);
		fails += check(readdir(d) != NULL);
		fails += check(closedir(d) == 0);
	}

	/* snprintf integer precision */
	char sbuf[32];
	snprintf(sbuf, sizeof(sbuf), "STCFN%.3d", 33);
	fails += check(strcmp(sbuf, "STCFN033") == 0);
	snprintf(sbuf, sizeof(sbuf), "%5.3d", 7);
	fails += check(strcmp(sbuf, "  007") == 0);
	snprintf(sbuf, sizeof(sbuf), "%.4x", 0x2a);
	fails += check(strcmp(sbuf, "002a") == 0);

	if (fails == 0) {
		puts("stellalib-c test_crispy_apis: ok");
		return 0;
	}
	return 1;
}
