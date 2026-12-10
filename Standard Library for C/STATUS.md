# stellalib-c Implementation Status

Auto-generated from [`status/headers.json`](status/headers.json) by [`status/gen_status.py`](status/gen_status.py).

## Overall Coverage

| Scope | Implemented | Partial | Missing | Total | Coverage |
| --- | ---: | ---: | ---: | ---: | ---: |
| **All (C23 + POSIX)** | 821 | 0 | 480 | 1301 | **63.1%** |
| C23 | 650 | 0 | 196 | 846 | 76.8% |
| POSIX | 171 | 0 | 284 | 455 | 37.6% |

## Header Summary

| Header | Standard | Implemented | Partial | Missing | Total | Coverage |
| --- | --- | ---: | ---: | ---: | ---: | ---: |
| [`<arpa/inet.h>`](#arpaineth) | POSIX | 4 | 0 | 0 | 4 | 100.0% |
| [`<complex.h>`](#complexh) | C23 | 16 | 0 | 8 | 24 | 66.7% |
| [`<cpio.h>`](#cpioh) | POSIX | 0 | 0 | 0 | 0 | N/A |
| [`<ctype.h>`](#ctypeh) | C23 + POSIX | 15 | 0 | 14 | 29 | 51.7% |
| [`<dirent.h>`](#direnth) | POSIX | 0 | 0 | 7 | 7 | 0.0% |
| [`<dlfcn.h>`](#dlfcnh) | POSIX | 0 | 0 | 5 | 5 | 0.0% |
| [`<endian.h>`](#endianh) | POSIX | 0 | 0 | 0 | 0 | N/A |
| [`<errno.h>`](#errnoh) | C23 + POSIX | 0 | 0 | 0 | 0 | N/A |
| [`<fcntl.h>`](#fcntlh) | POSIX | 6 | 0 | 0 | 6 | 100.0% |
| [`<fenv.h>`](#fenvh) | C23 | 13 | 0 | 0 | 13 | 100.0% |
| [`<float.h>`](#floath) | C23 | 0 | 0 | 0 | 0 | N/A |
| [`<fnmatch.h>`](#fnmatchh) | POSIX | 1 | 0 | 0 | 1 | 100.0% |
| [`<glob.h>`](#globh) | POSIX | 0 | 0 | 2 | 2 | 0.0% |
| [`<grp.h>`](#grph) | POSIX | 0 | 0 | 7 | 7 | 0.0% |
| [`<inttypes.h>`](#inttypesh) | C23 | 6 | 0 | 0 | 6 | 100.0% |
| [`<iso646.h>`](#iso646h) | C23 | 0 | 0 | 0 | 0 | N/A |
| [`<langinfo.h>`](#langinfoh) | POSIX | 0 | 0 | 2 | 2 | 0.0% |
| [`<libgen.h>`](#libgenh) | POSIX | 2 | 0 | 0 | 2 | 100.0% |
| [`<libintl.h>`](#libintlh) | POSIX | 0 | 0 | 15 | 15 | 0.0% |
| [`<limits.h>`](#limitsh) | C23 | 0 | 0 | 0 | 0 | N/A |
| [`<locale.h>`](#localeh) | C23 | 0 | 0 | 6 | 6 | 0.0% |
| [`<math.h>`](#mathh) | C23 | 255 | 0 | 122 | 377 | 67.6% |
| [`<memory.h>`](#memoryh) | POSIX | 0 | 0 | 0 | 0 | N/A |
| [`<net/if.h>`](#netifh) | POSIX | 0 | 0 | 4 | 4 | 0.0% |
| [`<netdb.h>`](#netdbh) | POSIX | 0 | 0 | 3 | 3 | 0.0% |
| [`<netinet/in.h>`](#netinetinh) | POSIX | 0 | 0 | 0 | 0 | N/A |
| [`<netinet/tcp.h>`](#netinettcph) | POSIX | 0 | 0 | 0 | 0 | N/A |
| [`<nl_types.h>`](#nl_typesh) | POSIX | 0 | 0 | 3 | 3 | 0.0% |
| [`<poll.h>`](#pollh) | POSIX | 2 | 0 | 0 | 2 | 100.0% |
| [`<pthread.h>`](#pthreadh) | POSIX | 0 | 0 | 83 | 83 | 0.0% |
| [`<pwd.h>`](#pwdh) | POSIX | 0 | 0 | 7 | 7 | 0.0% |
| [`<regex.h>`](#regexh) | POSIX | 0 | 0 | 4 | 4 | 0.0% |
| [`<sched.h>`](#schedh) | POSIX | 8 | 0 | 0 | 8 | 100.0% |
| [`<search.h>`](#searchh) | POSIX | 11 | 0 | 0 | 11 | 100.0% |
| [`<semaphore.h>`](#semaphoreh) | POSIX | 0 | 0 | 11 | 11 | 0.0% |
| [`<setjmp.h>`](#setjmph) | C23 + POSIX | 0 | 0 | 4 | 4 | 0.0% |
| [`<signal.h>`](#signalh) | C23 + POSIX | 0 | 0 | 19 | 19 | 0.0% |
| [`<spawn.h>`](#spawnh) | POSIX | 0 | 0 | 6 | 6 | 0.0% |
| [`<stdalign.h>`](#stdalignh) | C23 | 0 | 0 | 0 | 0 | N/A |
| [`<stdarg.h>`](#stdargh) | C23 | 0 | 0 | 0 | 0 | N/A |
| [`<stdbit.h>`](#stdbith) | C23 | 70 | 0 | 0 | 70 | 100.0% |
| [`<stdbool.h>`](#stdboolh) | C23 | 0 | 0 | 0 | 0 | N/A |
| [`<stdckdint.h>`](#stdckdinth) | C23 | 0 | 0 | 0 | 0 | N/A |
| [`<stddef.h>`](#stddefh) | C23 | 0 | 0 | 0 | 0 | N/A |
| [`<stdfix.h>`](#stdfixh) | C23 | 98 | 0 | 0 | 98 | 100.0% |
| [`<stdint.h>`](#stdinth) | C23 | 0 | 0 | 0 | 0 | N/A |
| [`<stdio.h>`](#stdioh) | C23 + POSIX | 61 | 0 | 0 | 61 | 100.0% |
| [`<stdlib.h>`](#stdlibh) | C23 + POSIX | 35 | 0 | 23 | 58 | 60.3% |
| [`<stdnoreturn.h>`](#stdnoreturnh) | C23 | 0 | 0 | 0 | 0 | N/A |
| [`<string.h>`](#stringh) | C23 + POSIX | 33 | 0 | 2 | 35 | 94.3% |
| [`<strings.h>`](#stringsh) | POSIX | 5 | 0 | 2 | 7 | 71.4% |
| [`<sys/fcntl.h>`](#sysfcntlh) | POSIX | 0 | 0 | 0 | 0 | N/A |
| [`<sys/ipc.h>`](#sysipch) | POSIX | 1 | 0 | 0 | 1 | 100.0% |
| [`<sys/mman.h>`](#sysmmanh) | POSIX | 13 | 0 | 0 | 13 | 100.0% |
| [`<sys/poll.h>`](#syspollh) | POSIX | 0 | 0 | 0 | 0 | N/A |
| [`<sys/random.h>`](#sysrandomh) | POSIX | 1 | 0 | 0 | 1 | 100.0% |
| [`<sys/resource.h>`](#sysresourceh) | POSIX | 5 | 0 | 0 | 5 | 100.0% |
| [`<sys/select.h>`](#sysselecth) | POSIX | 1 | 0 | 0 | 1 | 100.0% |
| [`<sys/sem.h>`](#syssemh) | POSIX | 0 | 0 | 3 | 3 | 0.0% |
| [`<sys/shm.h>`](#sysshmh) | POSIX | 0 | 0 | 4 | 4 | 0.0% |
| [`<sys/signal.h>`](#syssignalh) | POSIX | 0 | 0 | 0 | 0 | N/A |
| [`<sys/socket.h>`](#syssocketh) | POSIX | 0 | 0 | 18 | 18 | 0.0% |
| [`<sys/stat.h>`](#sysstath) | POSIX | 16 | 0 | 0 | 16 | 100.0% |
| [`<sys/statvfs.h>`](#sysstatvfsh) | POSIX | 2 | 0 | 0 | 2 | 100.0% |
| [`<sys/syslog.h>`](#syssyslogh) | POSIX | 0 | 0 | 0 | 0 | N/A |
| [`<sys/time.h>`](#systimeh) | POSIX | 4 | 0 | 0 | 4 | 100.0% |
| [`<sys/types.h>`](#systypesh) | POSIX | 0 | 0 | 0 | 0 | N/A |
| [`<sys/uio.h>`](#sysuioh) | POSIX | 2 | 0 | 0 | 2 | 100.0% |
| [`<sys/un.h>`](#sysunh) | POSIX | 0 | 0 | 0 | 0 | N/A |
| [`<sys/unistd.h>`](#sysunistdh) | POSIX | 0 | 0 | 0 | 0 | N/A |
| [`<sys/utsname.h>`](#sysutsnameh) | POSIX | 1 | 0 | 0 | 1 | 100.0% |
| [`<sys/wait.h>`](#syswaith) | POSIX | 4 | 0 | 0 | 4 | 100.0% |
| [`<syslog.h>`](#syslogh) | POSIX | 0 | 0 | 4 | 4 | 0.0% |
| [`<termios.h>`](#termiosh) | POSIX | 13 | 0 | 0 | 13 | 100.0% |
| [`<threads.h>`](#threadsh) | C23 | 0 | 0 | 25 | 25 | 0.0% |
| [`<time.h>`](#timeh) | C23 + POSIX | 28 | 0 | 1 | 29 | 96.6% |
| [`<uchar.h>`](#ucharh) | C23 | 0 | 0 | 0 | 0 | N/A |
| [`<ucontext.h>`](#ucontexth) | POSIX | 0 | 0 | 4 | 4 | 0.0% |
| [`<unistd.h>`](#unistdh) | POSIX | 28 | 0 | 49 | 77 | 36.4% |
| [`<wchar.h>`](#wcharh) | C23 + POSIX | 45 | 0 | 13 | 58 | 77.6% |
| [`<wctype.h>`](#wctypeh) | C23 | 16 | 0 | 0 | 16 | 100.0% |

## Per-Header Status

### `<arpa/inet.h>`

| Function | Standard | Status | Stella Target | Notes |
| --- | --- | --- | --- | --- |
| `inet_addr` | POSIX | Implemented | - | - |
| `inet_ntoa` | POSIX | Implemented | - | - |
| `inet_ntop` | POSIX | Implemented | - | - |
| `inet_pton` | POSIX | Implemented | - | - |

### `<complex.h>`

| Function | Standard | Status | Stella Target | Notes |
| --- | --- | --- | --- | --- |
| `cabs` | C23 | Implemented | - | - |
| `cabsf` | C23 | Implemented | - | - |
| `carg` | C23 | Implemented | - | - |
| `cargf` | C23 | Implemented | - | - |
| `cimag` | C23 | Implemented | - | - |
| `cimagf` | C23 | Implemented | - | - |
| `cimagf128` | C23 | Missing | - | - |
| `cimagf16` | C23 | Implemented | - | - |
| `cimagl` | C23 | Missing | - | - |
| `conj` | C23 | Implemented | - | - |
| `conjf` | C23 | Implemented | - | - |
| `conjf128` | C23 | Missing | - | - |
| `conjf16` | C23 | Implemented | - | - |
| `conjl` | C23 | Missing | - | - |
| `cproj` | C23 | Implemented | - | - |
| `cprojf` | C23 | Implemented | - | - |
| `cprojf128` | C23 | Missing | - | - |
| `cprojf16` | C23 | Implemented | - | - |
| `cprojl` | C23 | Missing | - | - |
| `creal` | C23 | Implemented | - | - |
| `crealf` | C23 | Implemented | - | - |
| `crealf128` | C23 | Missing | - | - |
| `crealf16` | C23 | Implemented | - | - |
| `creall` | C23 | Missing | - | - |

### `<cpio.h>`

_No functions tracked (types/macros only)._

### `<ctype.h>`

ASCII character classification and case conversion routed to std.char.ascii.

| Function | Standard | Status | Stella Target | Notes |
| --- | --- | --- | --- | --- |
| `isalnum` | C23 | Implemented | `std.char.ascii.is.alnum` | ASCII C locale |
| `isalnum_l` | POSIX | Missing | - | - |
| `isalpha` | C23 | Implemented | `std.char.ascii.is.alpha` | ASCII C locale |
| `isalpha_l` | POSIX | Missing | - | - |
| `isascii` | POSIX | Implemented | `std.char.ascii.is.ascii` | POSIX XSI |
| `isblank` | C23 | Implemented | `std.char.ascii.is.blank` | ASCII C locale |
| `isblank_l` | POSIX | Missing | - | - |
| `iscntrl` | C23 | Implemented | `std.char.ascii.is.cntrl` | ASCII C locale |
| `iscntrl_l` | POSIX | Missing | - | - |
| `isdigit` | C23 | Implemented | `std.char.ascii.is.digit` | ASCII C locale |
| `isdigit_l` | POSIX | Missing | - | - |
| `isgraph` | C23 | Implemented | `std.char.ascii.is.graph` | ASCII C locale |
| `isgraph_l` | POSIX | Missing | - | - |
| `islower` | C23 | Implemented | `std.char.ascii.is.lower` | ASCII C locale |
| `islower_l` | POSIX | Missing | - | - |
| `isprint` | C23 | Implemented | `std.char.ascii.is.print` | ASCII C locale |
| `isprint_l` | POSIX | Missing | - | - |
| `ispunct` | C23 | Implemented | `std.char.ascii.is.punct` | ASCII C locale |
| `ispunct_l` | POSIX | Missing | - | - |
| `isspace` | C23 | Implemented | `std.char.ascii.is.space` | ASCII C locale |
| `isspace_l` | POSIX | Missing | - | - |
| `isupper` | C23 | Implemented | `std.char.ascii.is.upper` | ASCII C locale |
| `isupper_l` | POSIX | Missing | - | - |
| `isxdigit` | C23 | Implemented | `std.char.ascii.is.xdigit` | ASCII C locale |
| `isxdigit_l` | POSIX | Missing | - | - |
| `tolower` | C23 | Implemented | `std.char.ascii.to.lower` | ASCII C locale |
| `tolower_l` | POSIX | Missing | - | - |
| `toupper` | C23 | Implemented | `std.char.ascii.to.upper` | ASCII C locale |
| `toupper_l` | POSIX | Missing | - | - |

### `<dirent.h>`

| Function | Standard | Status | Stella Target | Notes |
| --- | --- | --- | --- | --- |
| `alphasort` | POSIX | Missing | - | - |
| `closedir` | POSIX | Missing | - | - |
| `dirfd` | POSIX | Missing | - | - |
| `fdopendir` | POSIX | Missing | - | - |
| `opendir` | POSIX | Missing | - | - |
| `readdir` | POSIX | Missing | - | - |
| `scandir` | POSIX | Missing | - | - |

### `<dlfcn.h>`

| Function | Standard | Status | Stella Target | Notes |
| --- | --- | --- | --- | --- |
| `dladdr` | POSIX | Missing | - | - |
| `dlclose` | POSIX | Missing | - | - |
| `dlerror` | POSIX | Missing | - | - |
| `dlopen` | POSIX | Missing | - | - |
| `dlsym` | POSIX | Missing | - | - |

### `<endian.h>`

_No functions tracked (types/macros only)._

### `<errno.h>`

Error codes and global errno storage.

_No functions tracked (types/macros only)._

### `<fcntl.h>`

| Function | Standard | Status | Stella Target | Notes |
| --- | --- | --- | --- | --- |
| `creat` | POSIX | Implemented | - | - |
| `fcntl` | POSIX | Implemented | - | - |
| `open` | POSIX | Implemented | - | - |
| `openat` | POSIX | Implemented | - | - |
| `posix_fadvise` | POSIX | Implemented | - | - |
| `posix_fallocate` | POSIX | Implemented | - | - |

### `<fenv.h>`

| Function | Standard | Status | Stella Target | Notes |
| --- | --- | --- | --- | --- |
| `feclearexcept` | C23 | Implemented | - | - |
| `fegetenv` | C23 | Implemented | - | - |
| `fegetexceptflag` | C23 | Implemented | - | - |
| `fegetround` | C23 | Implemented | - | - |
| `feholdexcept` | C23 | Implemented | - | - |
| `feraiseexcept` | C23 | Implemented | - | - |
| `fesetenv` | C23 | Implemented | - | - |
| `fesetexcept` | C23 | Implemented | - | - |
| `fesetexceptflag` | C23 | Implemented | - | - |
| `fesetround` | C23 | Implemented | - | - |
| `fetestexcept` | C23 | Implemented | - | - |
| `fetestexceptflag` | C23 | Implemented | - | - |
| `feupdateenv` | C23 | Implemented | - | - |

### `<float.h>`

_No functions tracked (types/macros only)._

### `<fnmatch.h>`

| Function | Standard | Status | Stella Target | Notes |
| --- | --- | --- | --- | --- |
| `fnmatch` | POSIX | Implemented | - | - |

### `<glob.h>`

| Function | Standard | Status | Stella Target | Notes |
| --- | --- | --- | --- | --- |
| `glob` | POSIX | Missing | - | - |
| `globfree` | POSIX | Missing | - | - |

### `<grp.h>`

| Function | Standard | Status | Stella Target | Notes |
| --- | --- | --- | --- | --- |
| `endgrent` | POSIX | Missing | - | - |
| `getgrent` | POSIX | Missing | - | - |
| `getgrgid` | POSIX | Missing | - | - |
| `getgrgid_r` | POSIX | Missing | - | - |
| `getgrnam` | POSIX | Missing | - | - |
| `getgrnam_r` | POSIX | Missing | - | - |
| `setgrent` | POSIX | Missing | - | - |

### `<inttypes.h>`

| Function | Standard | Status | Stella Target | Notes |
| --- | --- | --- | --- | --- |
| `imaxabs` | C23 | Implemented | - | - |
| `imaxdiv` | C23 | Implemented | - | - |
| `strtoimax` | C23 | Implemented | - | - |
| `strtoumax` | C23 | Implemented | - | - |
| `wcstoimax` | C23 | Implemented | - | - |
| `wcstoumax` | C23 | Implemented | - | - |

### `<iso646.h>`

Alternative operator spellings.

_No functions tracked (types/macros only)._

### `<langinfo.h>`

| Function | Standard | Status | Stella Target | Notes |
| --- | --- | --- | --- | --- |
| `nl_langinfo` | POSIX | Missing | - | - |
| `nl_langinfo_l` | POSIX | Missing | - | - |

### `<libgen.h>`

| Function | Standard | Status | Stella Target | Notes |
| --- | --- | --- | --- | --- |
| `basename` | POSIX | Implemented | - | - |
| `dirname` | POSIX | Implemented | - | - |

### `<libintl.h>`

| Function | Standard | Status | Stella Target | Notes |
| --- | --- | --- | --- | --- |
| `bind_textdomain_codeset` | POSIX | Missing | - | - |
| `bindtextdomain` | POSIX | Missing | - | - |
| `dcgettext` | POSIX | Missing | - | - |
| `dcgettext_l` | POSIX | Missing | - | - |
| `dcngettext` | POSIX | Missing | - | - |
| `dcngettext_l` | POSIX | Missing | - | - |
| `dgettext` | POSIX | Missing | - | - |
| `dgettext_l` | POSIX | Missing | - | - |
| `dngettext` | POSIX | Missing | - | - |
| `dngettext_l` | POSIX | Missing | - | - |
| `gettext` | POSIX | Missing | - | - |
| `gettext_l` | POSIX | Missing | - | - |
| `ngettext` | POSIX | Missing | - | - |
| `ngettext_l` | POSIX | Missing | - | - |
| `textdomain` | POSIX | Missing | - | - |

### `<limits.h>`

_No functions tracked (types/macros only)._

### `<locale.h>`

| Function | Standard | Status | Stella Target | Notes |
| --- | --- | --- | --- | --- |
| `duplocale` | C23 | Missing | - | - |
| `freelocale` | C23 | Missing | - | - |
| `localeconv` | C23 | Missing | - | - |
| `newlocale` | C23 | Missing | - | - |
| `setlocale` | C23 | Missing | - | - |
| `uselocale` | C23 | Missing | - | - |

### `<math.h>`

Floating-point math routed to std.math.

| Function | Standard | Status | Stella Target | Notes |
| --- | --- | --- | --- | --- |
| `acos` | C23 | Implemented | `std.math.trig.acos` | - |
| `acosf` | C23 | Implemented | - | - |
| `acosf16` | C23 | Implemented | - | - |
| `acoshf` | C23 | Implemented | - | - |
| `acoshf16` | C23 | Implemented | - | - |
| `acospif` | C23 | Implemented | - | - |
| `acospif16` | C23 | Implemented | - | - |
| `asin` | C23 | Implemented | `std.math.trig.asin` | - |
| `asinf` | C23 | Implemented | - | - |
| `asinf16` | C23 | Implemented | - | - |
| `asinhf` | C23 | Implemented | - | - |
| `asinhf16` | C23 | Implemented | - | - |
| `asinpi` | C23 | Implemented | - | - |
| `asinpif` | C23 | Implemented | - | - |
| `asinpif16` | C23 | Implemented | - | - |
| `atan` | C23 | Implemented | `std.math.trig.atan` | - |
| `atan2` | C23 | Implemented | `std.math.trig.atan2` | - |
| `atan2f` | C23 | Implemented | - | - |
| `atan2f128` | C23 | Missing | - | - |
| `atan2f16` | C23 | Implemented | - | - |
| `atan2l` | C23 | Missing | - | - |
| `atanf` | C23 | Implemented | - | - |
| `atanf16` | C23 | Implemented | - | - |
| `atanhf` | C23 | Implemented | - | - |
| `atanhf16` | C23 | Implemented | - | - |
| `atanpif16` | C23 | Implemented | - | - |
| `canonicalize` | C23 | Implemented | - | - |
| `canonicalizef` | C23 | Implemented | - | - |
| `canonicalizef128` | C23 | Missing | - | - |
| `canonicalizef16` | C23 | Implemented | - | - |
| `canonicalizel` | C23 | Missing | - | - |
| `cbrt` | C23 | Implemented | `std.math.exp.cbrt` | - |
| `cbrtf` | C23 | Implemented | `std.math.exp.cbrt` | - |
| `cbrtf16` | C23 | Implemented | - | - |
| `ceil` | C23 | Implemented | `std.math.round.ceil` | - |
| `ceilf` | C23 | Implemented | `std.math.round.ceil` | - |
| `ceilf128` | C23 | Missing | - | - |
| `ceilf16` | C23 | Implemented | - | - |
| `ceill` | C23 | Missing | - | - |
| `copysign` | C23 | Implemented | - | - |
| `copysignf` | C23 | Implemented | - | - |
| `copysignf128` | C23 | Missing | - | - |
| `copysignf16` | C23 | Implemented | - | - |
| `copysignl` | C23 | Missing | - | - |
| `cos` | C23 | Implemented | `std.math.trig.cos` | - |
| `cosf` | C23 | Implemented | `std.math.trig.cos` | - |
| `cosf16` | C23 | Implemented | - | - |
| `cosh` | C23 | Implemented | `std.math.hyper.cosh` | - |
| `coshf` | C23 | Implemented | - | - |
| `coshf16` | C23 | Implemented | - | - |
| `cospif` | C23 | Implemented | - | - |
| `cospif16` | C23 | Implemented | - | - |
| `daddl` | C23 | Missing | - | - |
| `ddivl` | C23 | Missing | - | - |
| `dfmaf128` | C23 | Missing | - | - |
| `dfmal` | C23 | Missing | - | - |
| `dmull` | C23 | Missing | - | - |
| `dsqrtl` | C23 | Missing | - | - |
| `dsubl` | C23 | Missing | - | - |
| `erfcf16` | C23 | Implemented | - | - |
| `erff` | C23 | Implemented | - | - |
| `erff16` | C23 | Implemented | - | - |
| `exp` | C23 | Implemented | `std.math.exp.exp` | - |
| `exp10` | C23 | Implemented | - | - |
| `exp10f` | C23 | Implemented | - | - |
| `exp10f16` | C23 | Implemented | - | - |
| `exp10m1f` | C23 | Implemented | - | - |
| `exp10m1f16` | C23 | Implemented | - | - |
| `exp2` | C23 | Implemented | `std.math.exp.exp2` | - |
| `exp2f` | C23 | Implemented | - | - |
| `exp2f16` | C23 | Implemented | - | - |
| `exp2m1f` | C23 | Implemented | - | - |
| `exp2m1f16` | C23 | Implemented | - | - |
| `expf` | C23 | Implemented | - | - |
| `expf16` | C23 | Implemented | - | - |
| `expm1` | C23 | Implemented | `std.math.exp.expm1` | - |
| `expm1f` | C23 | Implemented | - | - |
| `expm1f16` | C23 | Implemented | - | - |
| `f16addf128` | C23 | Missing | - | - |
| `f16divf128` | C23 | Missing | - | - |
| `f16fmaf128` | C23 | Missing | - | - |
| `f16mulf128` | C23 | Missing | - | - |
| `f16subf128` | C23 | Missing | - | - |
| `fabs` | C23 | Implemented | `std.math.abs` | - |
| `fabsf` | C23 | Implemented | `std.math.abs` | - |
| `fabsf128` | C23 | Missing | - | - |
| `fabsf16` | C23 | Implemented | - | - |
| `fabsl` | C23 | Missing | - | - |
| `fadd` | C23 | Implemented | - | - |
| `faddl` | C23 | Missing | - | - |
| `fdim` | C23 | Implemented | - | - |
| `fdimf` | C23 | Implemented | - | - |
| `fdimf128` | C23 | Missing | - | - |
| `fdimf16` | C23 | Implemented | - | - |
| `fdiml` | C23 | Missing | - | - |
| `fdiv` | C23 | Implemented | - | - |
| `fdivl` | C23 | Missing | - | - |
| `ffma` | C23 | Implemented | - | - |
| `ffmal` | C23 | Missing | - | - |
| `floor` | C23 | Implemented | `std.math.round.floor` | - |
| `floorf` | C23 | Implemented | `std.math.round.floor` | - |
| `floorf128` | C23 | Missing | - | - |
| `floorf16` | C23 | Implemented | - | - |
| `floorl` | C23 | Missing | - | - |
| `fma` | C23 | Implemented | - | - |
| `fmaf` | C23 | Implemented | - | - |
| `fmaf16` | C23 | Implemented | - | - |
| `fmax` | C23 | Implemented | - | - |
| `fmaxf` | C23 | Implemented | - | - |
| `fmaxf128` | C23 | Missing | - | - |
| `fmaxf16` | C23 | Implemented | - | - |
| `fmaximum` | C23 | Implemented | - | - |
| `fmaximum_mag` | C23 | Implemented | - | - |
| `fmaximum_mag_num` | C23 | Implemented | - | - |
| `fmaximum_mag_numf` | C23 | Implemented | - | - |
| `fmaximum_mag_numf128` | C23 | Missing | - | - |
| `fmaximum_mag_numf16` | C23 | Implemented | - | - |
| `fmaximum_mag_numl` | C23 | Missing | - | - |
| `fmaximum_magf` | C23 | Implemented | - | - |
| `fmaximum_magf128` | C23 | Missing | - | - |
| `fmaximum_magf16` | C23 | Implemented | - | - |
| `fmaximum_magl` | C23 | Missing | - | - |
| `fmaximum_num` | C23 | Implemented | - | - |
| `fmaximum_numf` | C23 | Implemented | - | - |
| `fmaximum_numf128` | C23 | Missing | - | - |
| `fmaximum_numf16` | C23 | Implemented | - | - |
| `fmaximum_numl` | C23 | Missing | - | - |
| `fmaximumf` | C23 | Implemented | - | - |
| `fmaximumf128` | C23 | Missing | - | - |
| `fmaximumf16` | C23 | Implemented | - | - |
| `fmaximuml` | C23 | Missing | - | - |
| `fmaxl` | C23 | Missing | - | - |
| `fmin` | C23 | Implemented | - | - |
| `fminf` | C23 | Implemented | - | - |
| `fminf128` | C23 | Missing | - | - |
| `fminf16` | C23 | Implemented | - | - |
| `fminimum` | C23 | Implemented | - | - |
| `fminimum_mag` | C23 | Implemented | - | - |
| `fminimum_mag_num` | C23 | Implemented | - | - |
| `fminimum_mag_numf` | C23 | Implemented | - | - |
| `fminimum_mag_numf128` | C23 | Missing | - | - |
| `fminimum_mag_numf16` | C23 | Implemented | - | - |
| `fminimum_mag_numl` | C23 | Missing | - | - |
| `fminimum_magf` | C23 | Implemented | - | - |
| `fminimum_magf128` | C23 | Missing | - | - |
| `fminimum_magf16` | C23 | Implemented | - | - |
| `fminimum_magl` | C23 | Missing | - | - |
| `fminimum_num` | C23 | Implemented | - | - |
| `fminimum_numf` | C23 | Implemented | - | - |
| `fminimum_numf128` | C23 | Missing | - | - |
| `fminimum_numf16` | C23 | Implemented | - | - |
| `fminimum_numl` | C23 | Missing | - | - |
| `fminimumf` | C23 | Implemented | - | - |
| `fminimumf128` | C23 | Missing | - | - |
| `fminimumf16` | C23 | Implemented | - | - |
| `fminimuml` | C23 | Missing | - | - |
| `fminl` | C23 | Missing | - | - |
| `fmod` | C23 | Implemented | `std.math.remainder.fmod` | - |
| `fmodf` | C23 | Implemented | `std.math.remainder.fmod` | - |
| `fmodf128` | C23 | Missing | - | - |
| `fmodf16` | C23 | Implemented | - | - |
| `fmodl` | C23 | Missing | - | - |
| `fmul` | C23 | Implemented | - | - |
| `fmull` | C23 | Missing | - | - |
| `frexp` | C23 | Implemented | - | - |
| `frexpf` | C23 | Implemented | - | - |
| `frexpf128` | C23 | Missing | - | - |
| `frexpf16` | C23 | Implemented | - | - |
| `frexpl` | C23 | Missing | - | - |
| `fromfp` | C23 | Implemented | - | - |
| `fromfpf` | C23 | Implemented | - | - |
| `fromfpf128` | C23 | Missing | - | - |
| `fromfpf16` | C23 | Implemented | - | - |
| `fromfpl` | C23 | Missing | - | - |
| `fromfpx` | C23 | Implemented | - | - |
| `fromfpxf` | C23 | Implemented | - | - |
| `fromfpxf128` | C23 | Missing | - | - |
| `fromfpxf16` | C23 | Implemented | - | - |
| `fromfpxl` | C23 | Missing | - | - |
| `fsqrt` | C23 | Implemented | - | - |
| `fsqrtl` | C23 | Missing | - | - |
| `fsub` | C23 | Implemented | - | - |
| `fsubl` | C23 | Missing | - | - |
| `getpayload` | C23 | Implemented | - | - |
| `getpayloadf` | C23 | Implemented | - | - |
| `getpayloadf128` | C23 | Missing | - | - |
| `getpayloadf16` | C23 | Implemented | - | - |
| `getpayloadl` | C23 | Missing | - | - |
| `hypot` | C23 | Implemented | `std.math.exp.hypot` | - |
| `hypotf` | C23 | Implemented | `std.math.exp.hypot` | - |
| `hypotf16` | C23 | Implemented | - | - |
| `ilogb` | C23 | Implemented | - | - |
| `ilogbf` | C23 | Implemented | - | - |
| `ilogbf128` | C23 | Missing | - | - |
| `ilogbf16` | C23 | Implemented | - | - |
| `ilogbl` | C23 | Missing | - | - |
| `ldexp` | C23 | Implemented | - | - |
| `ldexpf` | C23 | Implemented | - | - |
| `ldexpf128` | C23 | Missing | - | - |
| `ldexpf16` | C23 | Implemented | - | - |
| `ldexpl` | C23 | Missing | - | - |
| `lgamma` | C23 | Implemented | - | - |
| `lgammaf` | C23 | Implemented | - | - |
| `lgammaf16` | C23 | Implemented | - | - |
| `lgammal` | C23 | Missing | - | - |
| `llogb` | C23 | Implemented | - | - |
| `llogbf` | C23 | Implemented | - | - |
| `llogbf128` | C23 | Missing | - | - |
| `llogbf16` | C23 | Implemented | - | - |
| `llogbl` | C23 | Missing | - | - |
| `llrint` | C23 | Implemented | - | - |
| `llrintf` | C23 | Implemented | - | - |
| `llrintf128` | C23 | Missing | - | - |
| `llrintf16` | C23 | Implemented | - | - |
| `llrintl` | C23 | Missing | - | - |
| `llround` | C23 | Implemented | - | - |
| `llroundf` | C23 | Implemented | - | - |
| `llroundf128` | C23 | Missing | - | - |
| `llroundf16` | C23 | Implemented | - | - |
| `llroundl` | C23 | Missing | - | - |
| `log` | C23 | Implemented | `std.math.exp.log` | - |
| `log10` | C23 | Implemented | `std.math.exp.log10` | - |
| `log10f` | C23 | Implemented | - | - |
| `log10f16` | C23 | Implemented | - | - |
| `log10p1f16` | C23 | Implemented | - | - |
| `log1p` | C23 | Implemented | `std.math.exp.log1p` | - |
| `log1pf` | C23 | Implemented | - | - |
| `log2` | C23 | Implemented | `std.math.exp.log2` | - |
| `log2f` | C23 | Implemented | - | - |
| `log2f16` | C23 | Implemented | - | - |
| `log2p1f16` | C23 | Implemented | - | - |
| `logb` | C23 | Implemented | - | - |
| `logbf` | C23 | Implemented | - | - |
| `logbf128` | C23 | Missing | - | - |
| `logbf16` | C23 | Implemented | - | - |
| `logbl` | C23 | Missing | - | - |
| `logf` | C23 | Implemented | - | - |
| `logf16` | C23 | Implemented | - | - |
| `lrint` | C23 | Implemented | - | - |
| `lrintf` | C23 | Implemented | - | - |
| `lrintf128` | C23 | Missing | - | - |
| `lrintf16` | C23 | Implemented | - | - |
| `lrintl` | C23 | Missing | - | - |
| `lround` | C23 | Implemented | - | - |
| `lroundf` | C23 | Implemented | - | - |
| `lroundf128` | C23 | Missing | - | - |
| `lroundf16` | C23 | Implemented | - | - |
| `lroundl` | C23 | Missing | - | - |
| `modf` | C23 | Implemented | - | - |
| `modff` | C23 | Implemented | - | - |
| `modff128` | C23 | Missing | - | - |
| `modff16` | C23 | Implemented | - | - |
| `modfl` | C23 | Missing | - | - |
| `nan` | C23 | Implemented | - | - |
| `nanf` | C23 | Implemented | - | - |
| `nanf128` | C23 | Missing | - | - |
| `nanf16` | C23 | Implemented | - | - |
| `nanl` | C23 | Missing | - | - |
| `nearbyint` | C23 | Implemented | - | - |
| `nearbyintf` | C23 | Implemented | - | - |
| `nearbyintf128` | C23 | Missing | - | - |
| `nearbyintf16` | C23 | Implemented | - | - |
| `nearbyintl` | C23 | Missing | - | - |
| `nextafter` | C23 | Implemented | - | - |
| `nextafterf` | C23 | Implemented | - | - |
| `nextafterf128` | C23 | Missing | - | - |
| `nextafterf16` | C23 | Implemented | - | - |
| `nextafterl` | C23 | Missing | - | - |
| `nextdown` | C23 | Implemented | - | - |
| `nextdownf` | C23 | Implemented | - | - |
| `nextdownf128` | C23 | Missing | - | - |
| `nextdownf16` | C23 | Implemented | - | - |
| `nextdownl` | C23 | Missing | - | - |
| `nexttoward` | C23 | Implemented | - | - |
| `nexttowardf` | C23 | Implemented | - | - |
| `nexttowardf16` | C23 | Implemented | - | - |
| `nexttowardl` | C23 | Missing | - | - |
| `nextup` | C23 | Implemented | - | - |
| `nextupf` | C23 | Implemented | - | - |
| `nextupf128` | C23 | Missing | - | - |
| `nextupf16` | C23 | Implemented | - | - |
| `nextupl` | C23 | Missing | - | - |
| `pow` | C23 | Implemented | `std.math.pow` | - |
| `powf` | C23 | Implemented | `std.math.pow` | - |
| `remainder` | C23 | Implemented | `std.math.remainder.remainder` | - |
| `remainderf` | C23 | Implemented | - | - |
| `remainderf128` | C23 | Missing | - | - |
| `remainderf16` | C23 | Implemented | - | - |
| `remainderl` | C23 | Missing | - | - |
| `remquo` | C23 | Implemented | - | - |
| `remquof` | C23 | Implemented | - | - |
| `remquof128` | C23 | Missing | - | - |
| `remquof16` | C23 | Implemented | - | - |
| `remquol` | C23 | Missing | - | - |
| `rint` | C23 | Implemented | - | - |
| `rintf` | C23 | Implemented | - | - |
| `rintf128` | C23 | Missing | - | - |
| `rintf16` | C23 | Implemented | - | - |
| `rintl` | C23 | Missing | - | - |
| `round` | C23 | Implemented | `std.math.round.round` | - |
| `roundeven` | C23 | Implemented | - | - |
| `roundevenf` | C23 | Implemented | - | - |
| `roundevenf128` | C23 | Missing | - | - |
| `roundevenf16` | C23 | Implemented | - | - |
| `roundevenl` | C23 | Missing | - | - |
| `roundf` | C23 | Implemented | `std.math.round.round` | - |
| `roundf128` | C23 | Missing | - | - |
| `roundf16` | C23 | Implemented | - | - |
| `roundl` | C23 | Missing | - | - |
| `rsqrtf` | C23 | Implemented | - | - |
| `rsqrtf16` | C23 | Implemented | - | - |
| `scalbln` | C23 | Implemented | - | - |
| `scalblnf` | C23 | Implemented | - | - |
| `scalblnf128` | C23 | Missing | - | - |
| `scalblnf16` | C23 | Implemented | - | - |
| `scalblnl` | C23 | Missing | - | - |
| `scalbn` | C23 | Implemented | - | - |
| `scalbnf` | C23 | Implemented | - | - |
| `scalbnf128` | C23 | Missing | - | - |
| `scalbnf16` | C23 | Implemented | - | - |
| `scalbnl` | C23 | Missing | - | - |
| `setpayload` | C23 | Implemented | - | - |
| `setpayloadf` | C23 | Implemented | - | - |
| `setpayloadf128` | C23 | Missing | - | - |
| `setpayloadf16` | C23 | Implemented | - | - |
| `setpayloadl` | C23 | Missing | - | - |
| `setpayloadsig` | C23 | Implemented | - | - |
| `setpayloadsigf` | C23 | Implemented | - | - |
| `setpayloadsigf128` | C23 | Missing | - | - |
| `setpayloadsigf16` | C23 | Implemented | - | - |
| `setpayloadsigl` | C23 | Missing | - | - |
| `sin` | C23 | Implemented | `std.math.trig.sin` | - |
| `sinf` | C23 | Implemented | `std.math.trig.sin` | - |
| `sinf16` | C23 | Implemented | - | - |
| `sinh` | C23 | Implemented | `std.math.hyper.sinh` | - |
| `sinhf` | C23 | Implemented | - | - |
| `sinhf16` | C23 | Implemented | - | - |
| `sinpif` | C23 | Implemented | - | - |
| `sinpif16` | C23 | Implemented | - | - |
| `sqrt` | C23 | Implemented | `std.math.sqrt` | - |
| `sqrtf` | C23 | Implemented | `std.math.sqrt` | - |
| `sqrtf128` | C23 | Missing | - | - |
| `sqrtf16` | C23 | Implemented | - | - |
| `sqrtl` | C23 | Missing | - | - |
| `tan` | C23 | Implemented | `std.math.trig.tan` | - |
| `tanf` | C23 | Implemented | `std.math.trig.tan` | - |
| `tanf16` | C23 | Implemented | - | - |
| `tanh` | C23 | Implemented | `std.math.hyper.tanh` | - |
| `tanhf` | C23 | Implemented | - | - |
| `tanhf16` | C23 | Implemented | - | - |
| `tanpif` | C23 | Implemented | - | - |
| `tanpif16` | C23 | Implemented | - | - |
| `totalorder` | C23 | Implemented | - | - |
| `totalorderf` | C23 | Implemented | - | - |
| `totalorderf128` | C23 | Missing | - | - |
| `totalorderf16` | C23 | Implemented | - | - |
| `totalorderl` | C23 | Missing | - | - |
| `totalordermag` | C23 | Implemented | - | - |
| `totalordermagf` | C23 | Implemented | - | - |
| `totalordermagf128` | C23 | Missing | - | - |
| `totalordermagf16` | C23 | Implemented | - | - |
| `totalordermagl` | C23 | Missing | - | - |
| `trunc` | C23 | Implemented | `std.math.round.trunc` | - |
| `truncf` | C23 | Implemented | `std.math.round.trunc` | - |
| `truncf128` | C23 | Missing | - | - |
| `truncf16` | C23 | Implemented | - | - |
| `truncl` | C23 | Missing | - | - |
| `ufromfp` | C23 | Implemented | - | - |
| `ufromfpf` | C23 | Implemented | - | - |
| `ufromfpf128` | C23 | Missing | - | - |
| `ufromfpf16` | C23 | Implemented | - | - |
| `ufromfpl` | C23 | Missing | - | - |
| `ufromfpx` | C23 | Implemented | - | - |
| `ufromfpxf` | C23 | Implemented | - | - |
| `ufromfpxf128` | C23 | Missing | - | - |
| `ufromfpxf16` | C23 | Implemented | - | - |
| `ufromfpxl` | C23 | Missing | - | - |

### `<memory.h>`

_No functions tracked (types/macros only)._

### `<net/if.h>`

| Function | Standard | Status | Stella Target | Notes |
| --- | --- | --- | --- | --- |
| `if_freenameindex` | POSIX | Missing | - | - |
| `if_indextoname` | POSIX | Missing | - | - |
| `if_nameindex` | POSIX | Missing | - | - |
| `if_nametoindex` | POSIX | Missing | - | - |

### `<netdb.h>`

| Function | Standard | Status | Stella Target | Notes |
| --- | --- | --- | --- | --- |
| `freeaddrinfo` | POSIX | Missing | - | - |
| `gai_strerror` | POSIX | Missing | - | - |
| `getaddrinfo` | POSIX | Missing | - | - |

### `<netinet/in.h>`

_No functions tracked (types/macros only)._

### `<netinet/tcp.h>`

_No functions tracked (types/macros only)._

### `<nl_types.h>`

| Function | Standard | Status | Stella Target | Notes |
| --- | --- | --- | --- | --- |
| `catclose` | POSIX | Missing | - | - |
| `catgets` | POSIX | Missing | - | - |
| `catopen` | POSIX | Missing | - | - |

### `<poll.h>`

| Function | Standard | Status | Stella Target | Notes |
| --- | --- | --- | --- | --- |
| `poll` | POSIX | Implemented | - | - |
| `ppoll` | POSIX | Implemented | - | - |

### `<pthread.h>`

| Function | Standard | Status | Stella Target | Notes |
| --- | --- | --- | --- | --- |
| `pthread_atfork` | POSIX | Missing | - | - |
| `pthread_attr_destroy` | POSIX | Missing | - | - |
| `pthread_attr_getdetachstate` | POSIX | Missing | - | - |
| `pthread_attr_getguardsize` | POSIX | Missing | - | - |
| `pthread_attr_getinheritsched` | POSIX | Missing | - | - |
| `pthread_attr_getschedparam` | POSIX | Missing | - | - |
| `pthread_attr_getschedpolicy` | POSIX | Missing | - | - |
| `pthread_attr_getscope` | POSIX | Missing | - | - |
| `pthread_attr_getstack` | POSIX | Missing | - | - |
| `pthread_attr_getstacksize` | POSIX | Missing | - | - |
| `pthread_attr_init` | POSIX | Missing | - | - |
| `pthread_attr_setdetachstate` | POSIX | Missing | - | - |
| `pthread_attr_setguardsize` | POSIX | Missing | - | - |
| `pthread_attr_setinheritsched` | POSIX | Missing | - | - |
| `pthread_attr_setschedparam` | POSIX | Missing | - | - |
| `pthread_attr_setschedpolicy` | POSIX | Missing | - | - |
| `pthread_attr_setscope` | POSIX | Missing | - | - |
| `pthread_attr_setstack` | POSIX | Missing | - | - |
| `pthread_attr_setstacksize` | POSIX | Missing | - | - |
| `pthread_barrier_destroy` | POSIX | Missing | - | - |
| `pthread_barrier_init` | POSIX | Missing | - | - |
| `pthread_barrier_wait` | POSIX | Missing | - | - |
| `pthread_cond_broadcast` | POSIX | Missing | - | - |
| `pthread_cond_clockwait` | POSIX | Missing | - | - |
| `pthread_cond_destroy` | POSIX | Missing | - | - |
| `pthread_cond_init` | POSIX | Missing | - | - |
| `pthread_cond_signal` | POSIX | Missing | - | - |
| `pthread_cond_timedwait` | POSIX | Missing | - | - |
| `pthread_cond_wait` | POSIX | Missing | - | - |
| `pthread_condattr_destroy` | POSIX | Missing | - | - |
| `pthread_condattr_getclock` | POSIX | Missing | - | - |
| `pthread_condattr_getpshared` | POSIX | Missing | - | - |
| `pthread_condattr_init` | POSIX | Missing | - | - |
| `pthread_condattr_setclock` | POSIX | Missing | - | - |
| `pthread_condattr_setpshared` | POSIX | Missing | - | - |
| `pthread_create` | POSIX | Missing | - | - |
| `pthread_detach` | POSIX | Missing | - | - |
| `pthread_equal` | POSIX | Missing | - | - |
| `pthread_exit` | POSIX | Missing | - | - |
| `pthread_getcpuclockid` | POSIX | Missing | - | - |
| `pthread_getschedparam` | POSIX | Missing | - | - |
| `pthread_getspecific` | POSIX | Missing | - | - |
| `pthread_join` | POSIX | Missing | - | - |
| `pthread_key_create` | POSIX | Missing | - | - |
| `pthread_key_delete` | POSIX | Missing | - | - |
| `pthread_mutex_destroy` | POSIX | Missing | - | - |
| `pthread_mutex_init` | POSIX | Missing | - | - |
| `pthread_mutex_lock` | POSIX | Missing | - | - |
| `pthread_mutex_timedlock` | POSIX | Missing | - | - |
| `pthread_mutex_trylock` | POSIX | Missing | - | - |
| `pthread_mutex_unlock` | POSIX | Missing | - | - |
| `pthread_mutexattr_destroy` | POSIX | Missing | - | - |
| `pthread_mutexattr_getpshared` | POSIX | Missing | - | - |
| `pthread_mutexattr_getrobust` | POSIX | Missing | - | - |
| `pthread_mutexattr_gettype` | POSIX | Missing | - | - |
| `pthread_mutexattr_init` | POSIX | Missing | - | - |
| `pthread_mutexattr_setpshared` | POSIX | Missing | - | - |
| `pthread_mutexattr_setrobust` | POSIX | Missing | - | - |
| `pthread_mutexattr_settype` | POSIX | Missing | - | - |
| `pthread_once` | POSIX | Missing | - | - |
| `pthread_rwlock_clockrdlock` | POSIX | Missing | - | - |
| `pthread_rwlock_clockwrlock` | POSIX | Missing | - | - |
| `pthread_rwlock_destroy` | POSIX | Missing | - | - |
| `pthread_rwlock_init` | POSIX | Missing | - | - |
| `pthread_rwlock_rdlock` | POSIX | Missing | - | - |
| `pthread_rwlock_timedrdlock` | POSIX | Missing | - | - |
| `pthread_rwlock_timedwrlock` | POSIX | Missing | - | - |
| `pthread_rwlock_tryrdlock` | POSIX | Missing | - | - |
| `pthread_rwlock_trywrlock` | POSIX | Missing | - | - |
| `pthread_rwlock_unlock` | POSIX | Missing | - | - |
| `pthread_rwlock_wrlock` | POSIX | Missing | - | - |
| `pthread_rwlockattr_destroy` | POSIX | Missing | - | - |
| `pthread_rwlockattr_getpshared` | POSIX | Missing | - | - |
| `pthread_rwlockattr_init` | POSIX | Missing | - | - |
| `pthread_rwlockattr_setpshared` | POSIX | Missing | - | - |
| `pthread_self` | POSIX | Missing | - | - |
| `pthread_setschedparam` | POSIX | Missing | - | - |
| `pthread_setspecific` | POSIX | Missing | - | - |
| `pthread_spin_destroy` | POSIX | Missing | - | - |
| `pthread_spin_init` | POSIX | Missing | - | - |
| `pthread_spin_lock` | POSIX | Missing | - | - |
| `pthread_spin_trylock` | POSIX | Missing | - | - |
| `pthread_spin_unlock` | POSIX | Missing | - | - |

### `<pwd.h>`

| Function | Standard | Status | Stella Target | Notes |
| --- | --- | --- | --- | --- |
| `endpwent` | POSIX | Missing | - | - |
| `getpwent` | POSIX | Missing | - | - |
| `getpwnam` | POSIX | Missing | - | - |
| `getpwnam_r` | POSIX | Missing | - | - |
| `getpwuid` | POSIX | Missing | - | - |
| `getpwuid_r` | POSIX | Missing | - | - |
| `setpwent` | POSIX | Missing | - | - |

### `<regex.h>`

| Function | Standard | Status | Stella Target | Notes |
| --- | --- | --- | --- | --- |
| `regcomp` | POSIX | Missing | - | - |
| `regerror` | POSIX | Missing | - | - |
| `regexec` | POSIX | Missing | - | - |
| `regfree` | POSIX | Missing | - | - |

### `<sched.h>`

| Function | Standard | Status | Stella Target | Notes |
| --- | --- | --- | --- | --- |
| `sched_get_priority_max` | POSIX | Implemented | - | - |
| `sched_get_priority_min` | POSIX | Implemented | - | - |
| `sched_getparam` | POSIX | Implemented | - | - |
| `sched_getscheduler` | POSIX | Implemented | - | - |
| `sched_rr_get_interval` | POSIX | Implemented | - | - |
| `sched_setparam` | POSIX | Implemented | - | - |
| `sched_setscheduler` | POSIX | Implemented | - | - |
| `sched_yield` | POSIX | Implemented | - | - |

### `<search.h>`

| Function | Standard | Status | Stella Target | Notes |
| --- | --- | --- | --- | --- |
| `hcreate` | POSIX | Implemented | - | - |
| `hdestroy_r` | POSIX | Implemented | - | - |
| `hsearch` | POSIX | Implemented | - | - |
| `insque` | POSIX | Implemented | - | - |
| `lfind` | POSIX | Implemented | - | - |
| `lsearch` | POSIX | Implemented | - | - |
| `remque` | POSIX | Implemented | - | - |
| `tdelete` | POSIX | Implemented | - | - |
| `tfind` | POSIX | Implemented | - | - |
| `tsearch` | POSIX | Implemented | - | - |
| `twalk` | POSIX | Implemented | - | - |

### `<semaphore.h>`

| Function | Standard | Status | Stella Target | Notes |
| --- | --- | --- | --- | --- |
| `sem_clockwait` | POSIX | Missing | - | - |
| `sem_close` | POSIX | Missing | - | - |
| `sem_destroy` | POSIX | Missing | - | - |
| `sem_getvalue` | POSIX | Missing | - | - |
| `sem_init` | POSIX | Missing | - | - |
| `sem_open` | POSIX | Missing | - | - |
| `sem_post` | POSIX | Missing | - | - |
| `sem_timedwait` | POSIX | Missing | - | - |
| `sem_trywait` | POSIX | Missing | - | - |
| `sem_unlink` | POSIX | Missing | - | - |
| `sem_wait` | POSIX | Missing | - | - |

### `<setjmp.h>`

| Function | Standard | Status | Stella Target | Notes |
| --- | --- | --- | --- | --- |
| `longjmp` | C23 | Missing | - | - |
| `setjmp` | C23 | Missing | - | - |
| `siglongjmp` | POSIX | Missing | - | - |
| `sigsetjmp` | POSIX | Missing | - | - |

### `<signal.h>`

| Function | Standard | Status | Stella Target | Notes |
| --- | --- | --- | --- | --- |
| `kill` | POSIX | Missing | - | - |
| `killpg` | POSIX | Missing | - | - |
| `pthread_kill` | POSIX | Missing | - | - |
| `pthread_sigmask` | POSIX | Missing | - | - |
| `raise` | C23 | Missing | - | - |
| `sigaction` | POSIX | Missing | - | - |
| `sigaddset` | POSIX | Missing | - | - |
| `sigaltstack` | POSIX | Missing | - | - |
| `sigdelset` | POSIX | Missing | - | - |
| `sigemptyset` | POSIX | Missing | - | - |
| `sigfillset` | POSIX | Missing | - | - |
| `sigismember` | POSIX | Missing | - | - |
| `signal` | C23 | Missing | - | - |
| `sigpending` | POSIX | Missing | - | - |
| `sigprocmask` | POSIX | Missing | - | - |
| `sigsuspend` | POSIX | Missing | - | - |
| `sigtimedwait` | POSIX | Missing | - | - |
| `sigwait` | POSIX | Missing | - | - |
| `sigwaitinfo` | POSIX | Missing | - | - |

### `<spawn.h>`

| Function | Standard | Status | Stella Target | Notes |
| --- | --- | --- | --- | --- |
| `posix_spawn` | POSIX | Missing | - | - |
| `posix_spawn_file_actions_addclose` | POSIX | Missing | - | - |
| `posix_spawn_file_actions_adddup2` | POSIX | Missing | - | - |
| `posix_spawn_file_actions_addopen` | POSIX | Missing | - | - |
| `posix_spawn_file_actions_destroy` | POSIX | Missing | - | - |
| `posix_spawn_file_actions_init` | POSIX | Missing | - | - |

### `<stdalign.h>`

C23 alignment specifier compatibility header.

_No functions tracked (types/macros only)._

### `<stdarg.h>`

Variable argument list macros.

_No functions tracked (types/macros only)._

### `<stdbit.h>`

| Function | Standard | Status | Stella Target | Notes |
| --- | --- | --- | --- | --- |
| `stdc_bit_ceil_uc` | C23 | Implemented | - | - |
| `stdc_bit_ceil_ui` | C23 | Implemented | - | - |
| `stdc_bit_ceil_ul` | C23 | Implemented | - | - |
| `stdc_bit_ceil_ull` | C23 | Implemented | - | - |
| `stdc_bit_ceil_us` | C23 | Implemented | - | - |
| `stdc_bit_floor_uc` | C23 | Implemented | - | - |
| `stdc_bit_floor_ui` | C23 | Implemented | - | - |
| `stdc_bit_floor_ul` | C23 | Implemented | - | - |
| `stdc_bit_floor_ull` | C23 | Implemented | - | - |
| `stdc_bit_floor_us` | C23 | Implemented | - | - |
| `stdc_bit_width_uc` | C23 | Implemented | - | - |
| `stdc_bit_width_ui` | C23 | Implemented | - | - |
| `stdc_bit_width_ul` | C23 | Implemented | - | - |
| `stdc_bit_width_ull` | C23 | Implemented | - | - |
| `stdc_bit_width_us` | C23 | Implemented | - | - |
| `stdc_count_ones_uc` | C23 | Implemented | - | - |
| `stdc_count_ones_ui` | C23 | Implemented | - | - |
| `stdc_count_ones_ul` | C23 | Implemented | - | - |
| `stdc_count_ones_ull` | C23 | Implemented | - | - |
| `stdc_count_ones_us` | C23 | Implemented | - | - |
| `stdc_count_zeros_uc` | C23 | Implemented | - | - |
| `stdc_count_zeros_ui` | C23 | Implemented | - | - |
| `stdc_count_zeros_ul` | C23 | Implemented | - | - |
| `stdc_count_zeros_ull` | C23 | Implemented | - | - |
| `stdc_count_zeros_us` | C23 | Implemented | - | - |
| `stdc_first_leading_one_uc` | C23 | Implemented | - | - |
| `stdc_first_leading_one_ui` | C23 | Implemented | - | - |
| `stdc_first_leading_one_ul` | C23 | Implemented | - | - |
| `stdc_first_leading_one_ull` | C23 | Implemented | - | - |
| `stdc_first_leading_one_us` | C23 | Implemented | - | - |
| `stdc_first_leading_zero_uc` | C23 | Implemented | - | - |
| `stdc_first_leading_zero_ui` | C23 | Implemented | - | - |
| `stdc_first_leading_zero_ul` | C23 | Implemented | - | - |
| `stdc_first_leading_zero_ull` | C23 | Implemented | - | - |
| `stdc_first_leading_zero_us` | C23 | Implemented | - | - |
| `stdc_first_trailing_one_uc` | C23 | Implemented | - | - |
| `stdc_first_trailing_one_ui` | C23 | Implemented | - | - |
| `stdc_first_trailing_one_ul` | C23 | Implemented | - | - |
| `stdc_first_trailing_one_ull` | C23 | Implemented | - | - |
| `stdc_first_trailing_one_us` | C23 | Implemented | - | - |
| `stdc_first_trailing_zero_uc` | C23 | Implemented | - | - |
| `stdc_first_trailing_zero_ui` | C23 | Implemented | - | - |
| `stdc_first_trailing_zero_ul` | C23 | Implemented | - | - |
| `stdc_first_trailing_zero_ull` | C23 | Implemented | - | - |
| `stdc_first_trailing_zero_us` | C23 | Implemented | - | - |
| `stdc_has_single_bit_uc` | C23 | Implemented | - | - |
| `stdc_has_single_bit_ui` | C23 | Implemented | - | - |
| `stdc_has_single_bit_ul` | C23 | Implemented | - | - |
| `stdc_has_single_bit_ull` | C23 | Implemented | - | - |
| `stdc_has_single_bit_us` | C23 | Implemented | - | - |
| `stdc_leading_ones_uc` | C23 | Implemented | - | - |
| `stdc_leading_ones_ui` | C23 | Implemented | - | - |
| `stdc_leading_ones_ul` | C23 | Implemented | - | - |
| `stdc_leading_ones_ull` | C23 | Implemented | - | - |
| `stdc_leading_ones_us` | C23 | Implemented | - | - |
| `stdc_leading_zeros_uc` | C23 | Implemented | - | - |
| `stdc_leading_zeros_ui` | C23 | Implemented | - | - |
| `stdc_leading_zeros_ul` | C23 | Implemented | - | - |
| `stdc_leading_zeros_ull` | C23 | Implemented | - | - |
| `stdc_leading_zeros_us` | C23 | Implemented | - | - |
| `stdc_trailing_ones_uc` | C23 | Implemented | - | - |
| `stdc_trailing_ones_ui` | C23 | Implemented | - | - |
| `stdc_trailing_ones_ul` | C23 | Implemented | - | - |
| `stdc_trailing_ones_ull` | C23 | Implemented | - | - |
| `stdc_trailing_ones_us` | C23 | Implemented | - | - |
| `stdc_trailing_zeros_uc` | C23 | Implemented | - | - |
| `stdc_trailing_zeros_ui` | C23 | Implemented | - | - |
| `stdc_trailing_zeros_ul` | C23 | Implemented | - | - |
| `stdc_trailing_zeros_ull` | C23 | Implemented | - | - |
| `stdc_trailing_zeros_us` | C23 | Implemented | - | - |

### `<stdbool.h>`

C23 bool/true/false compatibility header.

_No functions tracked (types/macros only)._

### `<stdckdint.h>`

_No functions tracked (types/macros only)._

### `<stddef.h>`

Freestanding types and macros (size_t, ptrdiff_t, NULL, offsetof).

_No functions tracked (types/macros only)._

### `<stdfix.h>`

| Function | Standard | Status | Stella Target | Notes |
| --- | --- | --- | --- | --- |
| `abshk` | C23 | Implemented | - | - |
| `abshr` | C23 | Implemented | - | - |
| `absk` | C23 | Implemented | - | - |
| `abslk` | C23 | Implemented | - | - |
| `abslr` | C23 | Implemented | - | - |
| `absr` | C23 | Implemented | - | - |
| `bitshk` | C23 | Implemented | - | - |
| `bitshr` | C23 | Implemented | - | - |
| `bitsk` | C23 | Implemented | - | - |
| `bitslk` | C23 | Implemented | - | - |
| `bitslr` | C23 | Implemented | - | - |
| `bitsr` | C23 | Implemented | - | - |
| `bitsuhk` | C23 | Implemented | - | - |
| `bitsuhr` | C23 | Implemented | - | - |
| `bitsuk` | C23 | Implemented | - | - |
| `bitsulk` | C23 | Implemented | - | - |
| `bitsulr` | C23 | Implemented | - | - |
| `bitsur` | C23 | Implemented | - | - |
| `countlshk` | C23 | Implemented | - | - |
| `countlshr` | C23 | Implemented | - | - |
| `countlsk` | C23 | Implemented | - | - |
| `countlslk` | C23 | Implemented | - | - |
| `countlslr` | C23 | Implemented | - | - |
| `countlsr` | C23 | Implemented | - | - |
| `countlsuhk` | C23 | Implemented | - | - |
| `countlsuhr` | C23 | Implemented | - | - |
| `countlsuk` | C23 | Implemented | - | - |
| `countlsulk` | C23 | Implemented | - | - |
| `countlsulr` | C23 | Implemented | - | - |
| `countlsur` | C23 | Implemented | - | - |
| `divik` | C23 | Implemented | - | - |
| `divilk` | C23 | Implemented | - | - |
| `divilr` | C23 | Implemented | - | - |
| `divir` | C23 | Implemented | - | - |
| `diviuk` | C23 | Implemented | - | - |
| `diviulk` | C23 | Implemented | - | - |
| `diviulr` | C23 | Implemented | - | - |
| `diviur` | C23 | Implemented | - | - |
| `exphk` | C23 | Implemented | - | - |
| `expk` | C23 | Implemented | - | - |
| `expuhk` | C23 | Implemented | - | - |
| `expuk` | C23 | Implemented | - | - |
| `hkbits` | C23 | Implemented | - | - |
| `hrbits` | C23 | Implemented | - | - |
| `idivk` | C23 | Implemented | - | - |
| `idivlk` | C23 | Implemented | - | - |
| `idivlr` | C23 | Implemented | - | - |
| `idivr` | C23 | Implemented | - | - |
| `idivuk` | C23 | Implemented | - | - |
| `idivulk` | C23 | Implemented | - | - |
| `idivulr` | C23 | Implemented | - | - |
| `idivur` | C23 | Implemented | - | - |
| `kbits` | C23 | Implemented | - | - |
| `kdivi` | C23 | Implemented | - | - |
| `lkbits` | C23 | Implemented | - | - |
| `lkdivi` | C23 | Implemented | - | - |
| `lrbits` | C23 | Implemented | - | - |
| `lrdivi` | C23 | Implemented | - | - |
| `mulik` | C23 | Implemented | - | - |
| `mulilk` | C23 | Implemented | - | - |
| `mulilr` | C23 | Implemented | - | - |
| `mulir` | C23 | Implemented | - | - |
| `muliuk` | C23 | Implemented | - | - |
| `muliulk` | C23 | Implemented | - | - |
| `muliulr` | C23 | Implemented | - | - |
| `muliur` | C23 | Implemented | - | - |
| `rbits` | C23 | Implemented | - | - |
| `rdivi` | C23 | Implemented | - | - |
| `roundhk` | C23 | Implemented | - | - |
| `roundhr` | C23 | Implemented | - | - |
| `roundk` | C23 | Implemented | - | - |
| `roundlk` | C23 | Implemented | - | - |
| `roundlr` | C23 | Implemented | - | - |
| `roundr` | C23 | Implemented | - | - |
| `rounduhk` | C23 | Implemented | - | - |
| `rounduhr` | C23 | Implemented | - | - |
| `rounduk` | C23 | Implemented | - | - |
| `roundulk` | C23 | Implemented | - | - |
| `roundulr` | C23 | Implemented | - | - |
| `roundur` | C23 | Implemented | - | - |
| `sqrtuhk` | C23 | Implemented | - | - |
| `sqrtuhr` | C23 | Implemented | - | - |
| `sqrtuk` | C23 | Implemented | - | - |
| `sqrtulk` | C23 | Implemented | - | - |
| `sqrtulr` | C23 | Implemented | - | - |
| `sqrtur` | C23 | Implemented | - | - |
| `uhkbits` | C23 | Implemented | - | - |
| `uhksqrtus` | C23 | Implemented | - | - |
| `uhrbits` | C23 | Implemented | - | - |
| `ukbits` | C23 | Implemented | - | - |
| `ukdivi` | C23 | Implemented | - | - |
| `uksqrtui` | C23 | Implemented | - | - |
| `ulkbits` | C23 | Implemented | - | - |
| `ulkdivi` | C23 | Implemented | - | - |
| `ulrbits` | C23 | Implemented | - | - |
| `ulrdivi` | C23 | Implemented | - | - |
| `urbits` | C23 | Implemented | - | - |
| `urdivi` | C23 | Implemented | - | - |

### `<stdint.h>`

Fixed-width integer types and limits.

_No functions tracked (types/macros only)._

### `<stdio.h>`

Standard I/O routed to std.io.fd and std.io.

| Function | Standard | Status | Stella Target | Notes |
| --- | --- | --- | --- | --- |
| `clearerr` | C23 | Implemented | - | - |
| `fclose` | C23 | Implemented | - | - |
| `fdopen` | POSIX | Implemented | - | - |
| `feof` | C23 | Implemented | - | - |
| `ferror` | C23 | Implemented | - | - |
| `fflush` | C23 | Implemented | - | - |
| `fgetc` | C23 | Implemented | - | - |
| `fgetpos` | C23 | Implemented | - | - |
| `fgets` | C23 | Implemented | - | - |
| `fileno` | POSIX | Implemented | - | - |
| `flockfile` | POSIX | Implemented | - | - |
| `fmemopen` | POSIX | Implemented | - | - |
| `fopen` | C23 | Implemented | - | - |
| `fprintf` | C23 | Implemented | - | - |
| `fputc` | C23 | Implemented | - | - |
| `fputs` | C23 | Implemented | - | - |
| `fread` | C23 | Implemented | - | - |
| `freopen` | C23 | Implemented | - | - |
| `fscanf` | C23 | Implemented | - | - |
| `fseek` | C23 | Implemented | - | - |
| `fseeko` | POSIX | Implemented | - | - |
| `fsetpos` | C23 | Implemented | - | - |
| `ftell` | C23 | Implemented | - | - |
| `ftello` | POSIX | Implemented | - | - |
| `funlockfile` | POSIX | Implemented | - | - |
| `fwrite` | C23 | Implemented | - | - |
| `getc` | C23 | Implemented | - | - |
| `getc_unlocked` | POSIX | Implemented | - | - |
| `getchar` | C23 | Implemented | `std.io.fd.in` | Reads single byte from fd 0 |
| `getchar_unlocked` | POSIX | Implemented | - | - |
| `getdelim` | POSIX | Implemented | - | - |
| `getline` | POSIX | Implemented | - | - |
| `pclose` | POSIX | Implemented | - | - |
| `perror` | C23 | Implemented | - | - |
| `popen` | POSIX | Implemented | - | - |
| `printf` | C23 | Implemented | - | - |
| `putc` | C23 | Implemented | - | - |
| `putc_unlocked` | POSIX | Implemented | - | - |
| `putchar` | C23 | Implemented | `std.io.fd.out` | Writes single byte to fd 1 |
| `putchar_unlocked` | POSIX | Implemented | - | - |
| `puts` | C23 | Implemented | `std.io.write` | Writes string + newline to fd 1 |
| `remove` | C23 | Implemented | - | - |
| `rename` | C23 | Implemented | - | - |
| `renameat` | POSIX | Implemented | - | - |
| `rewind` | C23 | Implemented | - | - |
| `scanf` | C23 | Implemented | - | - |
| `setbuf` | C23 | Implemented | - | - |
| `setvbuf` | C23 | Implemented | - | - |
| `snprintf` | C23 | Implemented | - | - |
| `sprintf` | C23 | Implemented | - | - |
| `sscanf` | C23 | Implemented | - | - |
| `tmpfile` | C23 | Implemented | - | - |
| `tmpnam` | C23 | Implemented | - | - |
| `ungetc` | C23 | Implemented | - | - |
| `vfprintf` | C23 | Implemented | - | - |
| `vfscanf` | C23 | Implemented | - | - |
| `vprintf` | C23 | Implemented | - | - |
| `vscanf` | C23 | Implemented | - | - |
| `vsnprintf` | C23 | Implemented | - | - |
| `vsprintf` | C23 | Implemented | - | - |
| `vsscanf` | C23 | Implemented | - | - |

### `<stdlib.h>`

Memory allocation routed to std.mem.HeapAllocator<PageAllocator>, process control to std.proc.

| Function | Standard | Status | Stella Target | Notes |
| --- | --- | --- | --- | --- |
| `_Exit` | C23 | Implemented | `std.proc.exit` | - |
| `a64l` | POSIX | Implemented | - | - |
| `abort` | C23 | Implemented | `std.proc.abort` | - |
| `abs` | C23 | Implemented | `std.math.abs` | - |
| `at_quick_exit` | C23 | Implemented | - | - |
| `atexit` | C23 | Implemented | - | - |
| `atof` | C23 | Implemented | - | - |
| `atoi` | C23 | Implemented | `c.stdlib` | - |
| `atol` | C23 | Implemented | `c.stdlib` | - |
| `atoll` | C23 | Implemented | - | - |
| `bsearch` | C23 | Implemented | - | - |
| `div` | C23 | Implemented | - | - |
| `exit` | C23 | Implemented | `std.proc.exit` | atexit handlers not yet wired |
| `getenv` | C23 | Missing | - | - |
| `labs` | C23 | Implemented | `std.math.abs` | - |
| `ldiv` | C23 | Implemented | - | - |
| `llabs` | C23 | Implemented | `std.math.abs` | - |
| `lldiv` | C23 | Implemented | - | - |
| `mblen` | C23 | Implemented | - | - |
| `mbstowcs` | C23 | Implemented | - | - |
| `mbtowc` | C23 | Implemented | - | - |
| `memalignment` | C23 | Implemented | - | - |
| `mkdtemp` | POSIX | Missing | - | - |
| `mkostemp` | POSIX | Missing | - | - |
| `mkstemp` | POSIX | Missing | - | - |
| `posix_memalign` | POSIX | Implemented | - | - |
| `putenv` | POSIX | Missing | - | - |
| `qsort` | C23 | Implemented | - | - |
| `qsort_r` | POSIX | Implemented | - | - |
| `quick_exit` | C23 | Implemented | - | - |
| `rand` | C23 | Implemented | - | - |
| `realpath` | POSIX | Missing | - | - |
| `secure_getenv` | POSIX | Missing | - | - |
| `setenv` | POSIX | Missing | - | - |
| `srand` | C23 | Implemented | - | - |
| `strfromd` | C23 | Missing | - | - |
| `strfromf` | C23 | Missing | - | - |
| `strfromf128` | C23 | Missing | - | - |
| `strfroml` | C23 | Missing | - | - |
| `strtod` | C23 | Implemented | - | - |
| `strtod_l` | C23 | Missing | - | - |
| `strtof` | C23 | Implemented | - | - |
| `strtof128` | C23 | Missing | - | - |
| `strtof_l` | C23 | Missing | - | - |
| `strtol` | C23 | Implemented | - | - |
| `strtol_l` | C23 | Missing | - | - |
| `strtold` | C23 | Missing | - | - |
| `strtold_l` | C23 | Missing | - | - |
| `strtoll` | C23 | Implemented | - | - |
| `strtoll_l` | C23 | Missing | - | - |
| `strtoul` | C23 | Implemented | - | - |
| `strtoul_l` | C23 | Missing | - | - |
| `strtoull` | C23 | Implemented | - | - |
| `strtoull_l` | C23 | Missing | - | - |
| `system` | C23 | Missing | - | - |
| `unsetenv` | POSIX | Missing | - | - |
| `wcstombs` | C23 | Implemented | - | - |
| `wctomb` | C23 | Implemented | - | - |

### `<stdnoreturn.h>`

C23 noreturn compatibility header.

_No functions tracked (types/macros only)._

### `<string.h>`

String and memory operations routed to std.str and std.mem.

| Function | Standard | Status | Stella Target | Notes |
| --- | --- | --- | --- | --- |
| `memccpy` | POSIX | Implemented | - | - |
| `memchr` | C23 | Implemented | `std.str.find.substring` | - |
| `memcmp` | C23 | Implemented | `std.str.cmp` | - |
| `memcpy` | C23 | Implemented | `std.mem.copy` | - |
| `memmove` | C23 | Implemented | `std.mem.move` | - |
| `mempcpy` | POSIX | Implemented | - | - |
| `memset` | C23 | Implemented | `std.mem.set` | - |
| `memset_explicit` | C23 | Implemented | - | - |
| `stpcpy` | POSIX | Implemented | - | - |
| `stpncpy` | POSIX | Implemented | - | - |
| `strcat` | C23 | Implemented | `std.mem.copy` | - |
| `strchr` | C23 | Implemented | `std.str.find.substring` | - |
| `strcmp` | C23 | Implemented | `std.str.cmp` | - |
| `strcoll` | C23 | Implemented | - | - |
| `strcoll_l` | C23 | Missing | - | - |
| `strcpy` | C23 | Implemented | `std.mem.copy` | - |
| `strcspn` | C23 | Implemented | - | - |
| `strdup` | C23 | Implemented | - | - |
| `strerror` | C23 | Implemented | - | - |
| `strlen` | C23 | Implemented | `std.str.c.len` | - |
| `strncat` | C23 | Implemented | - | - |
| `strncmp` | C23 | Implemented | `std.str.cmp` | - |
| `strncpy` | C23 | Implemented | `std.mem.copy` | Pads remainder with std.mem.set |
| `strndup` | C23 | Implemented | - | - |
| `strnlen` | POSIX | Implemented | `c.string` | - |
| `strnlen_s` | C23 | Implemented | - | - |
| `strpbrk` | C23 | Implemented | - | - |
| `strrchr` | C23 | Implemented | `c.string` | - |
| `strsignal` | POSIX | Implemented | - | - |
| `strspn` | C23 | Implemented | - | - |
| `strstr` | C23 | Implemented | `std.str.find.substring` | - |
| `strtok` | C23 | Implemented | - | - |
| `strtok_r` | POSIX | Implemented | - | - |
| `strxfrm` | C23 | Implemented | - | - |
| `strxfrm_l` | C23 | Missing | - | - |

### `<strings.h>`

| Function | Standard | Status | Stella Target | Notes |
| --- | --- | --- | --- | --- |
| `ffs` | POSIX | Implemented | - | - |
| `ffsl` | POSIX | Implemented | - | - |
| `ffsll` | POSIX | Implemented | - | - |
| `strcasecmp` | POSIX | Implemented | - | - |
| `strcasecmp_l` | POSIX | Missing | - | - |
| `strncasecmp` | POSIX | Implemented | - | - |
| `strncasecmp_l` | POSIX | Missing | - | - |

### `<sys/fcntl.h>`

_No functions tracked (types/macros only)._

### `<sys/ipc.h>`

| Function | Standard | Status | Stella Target | Notes |
| --- | --- | --- | --- | --- |
| `ftok` | POSIX | Implemented | - | - |

### `<sys/mman.h>`

| Function | Standard | Status | Stella Target | Notes |
| --- | --- | --- | --- | --- |
| `madvise` | POSIX | Implemented | - | - |
| `mlock` | POSIX | Implemented | - | - |
| `mlockall` | POSIX | Implemented | - | - |
| `mmap` | POSIX | Implemented | - | - |
| `mprotect` | POSIX | Implemented | - | - |
| `mremap` | POSIX | Implemented | - | - |
| `msync` | POSIX | Implemented | - | - |
| `munlock` | POSIX | Implemented | - | - |
| `munlockall` | POSIX | Implemented | - | - |
| `munmap` | POSIX | Implemented | - | - |
| `posix_madvise` | POSIX | Implemented | - | - |
| `shm_open` | POSIX | Implemented | - | - |
| `shm_unlink` | POSIX | Implemented | - | - |

### `<sys/poll.h>`

_No functions tracked (types/macros only)._

### `<sys/random.h>`

| Function | Standard | Status | Stella Target | Notes |
| --- | --- | --- | --- | --- |
| `getentropy` | POSIX | Implemented | - | - |

### `<sys/resource.h>`

| Function | Standard | Status | Stella Target | Notes |
| --- | --- | --- | --- | --- |
| `getpriority` | POSIX | Implemented | - | - |
| `getrlimit` | POSIX | Implemented | - | - |
| `getrusage` | POSIX | Implemented | - | - |
| `setpriority` | POSIX | Implemented | - | - |
| `setrlimit` | POSIX | Implemented | - | - |

### `<sys/select.h>`

| Function | Standard | Status | Stella Target | Notes |
| --- | --- | --- | --- | --- |
| `pselect` | POSIX | Implemented | - | - |

### `<sys/sem.h>`

| Function | Standard | Status | Stella Target | Notes |
| --- | --- | --- | --- | --- |
| `semctl` | POSIX | Missing | - | - |
| `semget` | POSIX | Missing | - | - |
| `semop` | POSIX | Missing | - | - |

### `<sys/shm.h>`

| Function | Standard | Status | Stella Target | Notes |
| --- | --- | --- | --- | --- |
| `shmat` | POSIX | Missing | - | - |
| `shmctl` | POSIX | Missing | - | - |
| `shmdt` | POSIX | Missing | - | - |
| `shmget` | POSIX | Missing | - | - |

### `<sys/signal.h>`

_No functions tracked (types/macros only)._

### `<sys/socket.h>`

| Function | Standard | Status | Stella Target | Notes |
| --- | --- | --- | --- | --- |
| `accept` | POSIX | Missing | - | - |
| `bind` | POSIX | Missing | - | - |
| `connect` | POSIX | Missing | - | - |
| `getpeername` | POSIX | Missing | - | - |
| `getsockname` | POSIX | Missing | - | - |
| `getsockopt` | POSIX | Missing | - | - |
| `listen` | POSIX | Missing | - | - |
| `recv` | POSIX | Missing | - | - |
| `recvfrom` | POSIX | Missing | - | - |
| `recvmsg` | POSIX | Missing | - | - |
| `send` | POSIX | Missing | - | - |
| `sendmsg` | POSIX | Missing | - | - |
| `sendto` | POSIX | Missing | - | - |
| `setsockopt` | POSIX | Missing | - | - |
| `shutdown` | POSIX | Missing | - | - |
| `sockatmark` | POSIX | Missing | - | - |
| `socket` | POSIX | Missing | - | - |
| `socketpair` | POSIX | Missing | - | - |

### `<sys/stat.h>`

| Function | Standard | Status | Stella Target | Notes |
| --- | --- | --- | --- | --- |
| `chmod` | POSIX | Implemented | - | - |
| `fchmod` | POSIX | Implemented | - | - |
| `fchmodat` | POSIX | Implemented | - | - |
| `fstat` | POSIX | Implemented | - | - |
| `fstatat` | POSIX | Implemented | - | - |
| `futimens` | POSIX | Implemented | - | - |
| `lstat` | POSIX | Implemented | - | - |
| `mkdir` | POSIX | Implemented | - | - |
| `mkdirat` | POSIX | Implemented | - | - |
| `mkfifo` | POSIX | Implemented | - | - |
| `mkfifoat` | POSIX | Implemented | - | - |
| `mknod` | POSIX | Implemented | - | - |
| `mknodat` | POSIX | Implemented | - | - |
| `stat` | POSIX | Implemented | - | - |
| `umask` | POSIX | Implemented | - | - |
| `utimensat` | POSIX | Implemented | - | - |

### `<sys/statvfs.h>`

| Function | Standard | Status | Stella Target | Notes |
| --- | --- | --- | --- | --- |
| `fstatvfs` | POSIX | Implemented | - | - |
| `statvfs` | POSIX | Implemented | - | - |

### `<sys/syslog.h>`

_No functions tracked (types/macros only)._

### `<sys/time.h>`

| Function | Standard | Status | Stella Target | Notes |
| --- | --- | --- | --- | --- |
| `getitimer` | POSIX | Implemented | - | - |
| `gettimeofday` | POSIX | Implemented | - | - |
| `setitimer` | POSIX | Implemented | - | - |
| `utimes` | POSIX | Implemented | - | - |

### `<sys/types.h>`

_No functions tracked (types/macros only)._

### `<sys/uio.h>`

| Function | Standard | Status | Stella Target | Notes |
| --- | --- | --- | --- | --- |
| `readv` | POSIX | Implemented | - | - |
| `writev` | POSIX | Implemented | - | - |

### `<sys/un.h>`

_No functions tracked (types/macros only)._

### `<sys/unistd.h>`

_No functions tracked (types/macros only)._

### `<sys/utsname.h>`

| Function | Standard | Status | Stella Target | Notes |
| --- | --- | --- | --- | --- |
| `uname` | POSIX | Implemented | - | - |

### `<sys/wait.h>`

| Function | Standard | Status | Stella Target | Notes |
| --- | --- | --- | --- | --- |
| `wait` | POSIX | Implemented | - | - |
| `wait4` | POSIX | Implemented | - | - |
| `waitid` | POSIX | Implemented | - | - |
| `waitpid` | POSIX | Implemented | - | - |

### `<syslog.h>`

| Function | Standard | Status | Stella Target | Notes |
| --- | --- | --- | --- | --- |
| `closelog` | POSIX | Missing | - | - |
| `openlog` | POSIX | Missing | - | - |
| `setlogmask` | POSIX | Missing | - | - |
| `syslog` | POSIX | Missing | - | - |

### `<termios.h>`

| Function | Standard | Status | Stella Target | Notes |
| --- | --- | --- | --- | --- |
| `cfgetispeed` | POSIX | Implemented | - | - |
| `cfgetospeed` | POSIX | Implemented | - | - |
| `cfsetispeed` | POSIX | Implemented | - | - |
| `cfsetospeed` | POSIX | Implemented | - | - |
| `tcdrain` | POSIX | Implemented | - | - |
| `tcflow` | POSIX | Implemented | - | - |
| `tcflush` | POSIX | Implemented | - | - |
| `tcgetattr` | POSIX | Implemented | - | - |
| `tcgetsid` | POSIX | Implemented | - | - |
| `tcgetwinsize` | POSIX | Implemented | - | - |
| `tcsendbreak` | POSIX | Implemented | - | - |
| `tcsetattr` | POSIX | Implemented | - | - |
| `tcsetwinsize` | POSIX | Implemented | - | - |

### `<threads.h>`

| Function | Standard | Status | Stella Target | Notes |
| --- | --- | --- | --- | --- |
| `call_once` | C23 | Missing | - | - |
| `cnd_broadcast` | C23 | Missing | - | - |
| `cnd_destroy` | C23 | Missing | - | - |
| `cnd_init` | C23 | Missing | - | - |
| `cnd_signal` | C23 | Missing | - | - |
| `cnd_timedwait` | C23 | Missing | - | - |
| `cnd_wait` | C23 | Missing | - | - |
| `mtx_destroy` | C23 | Missing | - | - |
| `mtx_init` | C23 | Missing | - | - |
| `mtx_lock` | C23 | Missing | - | - |
| `mtx_timedlock` | C23 | Missing | - | - |
| `mtx_trylock` | C23 | Missing | - | - |
| `mtx_unlock` | C23 | Missing | - | - |
| `thrd_create` | C23 | Missing | - | - |
| `thrd_current` | C23 | Missing | - | - |
| `thrd_detach` | C23 | Missing | - | - |
| `thrd_equal` | C23 | Missing | - | - |
| `thrd_exit` | C23 | Missing | - | - |
| `thrd_join` | C23 | Missing | - | - |
| `thrd_sleep` | C23 | Missing | - | - |
| `thrd_yield` | C23 | Missing | - | - |
| `tss_create` | C23 | Missing | - | - |
| `tss_delete` | C23 | Missing | - | - |
| `tss_get` | C23 | Missing | - | - |
| `tss_set` | C23 | Missing | - | - |

### `<time.h>`

| Function | Standard | Status | Stella Target | Notes |
| --- | --- | --- | --- | --- |
| `asctime` | C23 | Implemented | - | - |
| `asctime_r` | C23 | Implemented | - | - |
| `clock` | C23 | Implemented | - | - |
| `clock_getcpuclockid` | POSIX | Implemented | - | - |
| `clock_getres` | POSIX | Implemented | - | - |
| `clock_gettime` | POSIX | Implemented | - | - |
| `clock_nanosleep` | POSIX | Implemented | - | - |
| `clock_settime` | POSIX | Implemented | - | - |
| `ctime` | C23 | Implemented | - | - |
| `ctime_r` | C23 | Implemented | - | - |
| `difftime` | C23 | Implemented | - | - |
| `gmtime` | C23 | Implemented | - | - |
| `gmtime_r` | C23 | Implemented | - | - |
| `localtime` | C23 | Implemented | - | - |
| `localtime_r` | C23 | Implemented | - | - |
| `mktime` | C23 | Implemented | - | - |
| `nanosleep` | POSIX | Implemented | - | - |
| `strftime` | C23 | Implemented | - | - |
| `strftime_l` | C23 | Missing | - | - |
| `strptime` | C23 | Implemented | - | - |
| `time` | C23 | Implemented | - | - |
| `timegm` | C23 | Implemented | - | - |
| `timer_create` | POSIX | Implemented | - | - |
| `timer_delete` | POSIX | Implemented | - | - |
| `timer_getoverrun` | POSIX | Implemented | - | - |
| `timer_gettime` | POSIX | Implemented | - | - |
| `timer_settime` | POSIX | Implemented | - | - |
| `timespec_get` | C23 | Implemented | - | - |
| `tzset` | POSIX | Implemented | - | - |

### `<uchar.h>`

_No functions tracked (types/macros only)._

### `<ucontext.h>`

| Function | Standard | Status | Stella Target | Notes |
| --- | --- | --- | --- | --- |
| `getcontext` | POSIX | Missing | - | - |
| `makecontext` | POSIX | Missing | - | - |
| `setcontext` | POSIX | Missing | - | - |
| `swapcontext` | POSIX | Missing | - | - |

### `<unistd.h>`

POSIX file descriptor and process wrappers routed to std.arch.io and std.proc.

| Function | Standard | Status | Stella Target | Notes |
| --- | --- | --- | --- | --- |
| `_exit` | POSIX | Implemented | `std.proc.exit` | - |
| `access` | POSIX | Missing | - | - |
| `alarm` | POSIX | Missing | - | - |
| `chdir` | POSIX | Implemented | - | - |
| `chown` | POSIX | Missing | - | - |
| `close` | POSIX | Implemented | `std.arch.io.close` | - |
| `confstr` | POSIX | Missing | - | - |
| `dup` | POSIX | Implemented | - | - |
| `dup2` | POSIX | Implemented | - | - |
| `dup3` | POSIX | Implemented | - | - |
| `execl` | POSIX | Missing | - | - |
| `execle` | POSIX | Missing | - | - |
| `execlp` | POSIX | Missing | - | - |
| `execv` | POSIX | Missing | - | - |
| `execve` | POSIX | Missing | - | - |
| `execvp` | POSIX | Missing | - | - |
| `faccessat` | POSIX | Missing | - | - |
| `fchdir` | POSIX | Implemented | - | - |
| `fchown` | POSIX | Missing | - | - |
| `fchownat` | POSIX | Missing | - | - |
| `fdatasync` | POSIX | Implemented | - | - |
| `fexecve` | POSIX | Missing | - | - |
| `fork` | POSIX | Missing | - | - |
| `fpathconf` | POSIX | Missing | - | - |
| `fsync` | POSIX | Implemented | - | - |
| `ftruncate` | POSIX | Implemented | - | - |
| `getcwd` | POSIX | Missing | - | - |
| `getegid` | POSIX | Implemented | - | - |
| `geteuid` | POSIX | Implemented | - | - |
| `getgid` | POSIX | Implemented | - | - |
| `getgroups` | POSIX | Missing | - | - |
| `gethostname` | POSIX | Missing | - | - |
| `getopt` | POSIX | Missing | - | - |
| `getpgid` | POSIX | Implemented | - | - |
| `getpgrp` | POSIX | Implemented | - | - |
| `getpid` | POSIX | Implemented | - | - |
| `getppid` | POSIX | Implemented | - | - |
| `getsid` | POSIX | Implemented | - | - |
| `getuid` | POSIX | Implemented | - | - |
| `isatty` | POSIX | Implemented | - | - |
| `lchown` | POSIX | Missing | - | - |
| `link` | POSIX | Missing | - | - |
| `linkat` | POSIX | Missing | - | - |
| `lockf` | POSIX | Missing | - | - |
| `lseek` | POSIX | Implemented | - | - |
| `nice` | POSIX | Missing | - | - |
| `pathconf` | POSIX | Missing | - | - |
| `pause` | POSIX | Missing | - | - |
| `pipe` | POSIX | Missing | - | - |
| `posix_close` | POSIX | Missing | - | - |
| `pread` | POSIX | Missing | - | - |
| `pwrite` | POSIX | Missing | - | - |
| `read` | POSIX | Implemented | `std.arch.io.read` | - |
| `readlink` | POSIX | Missing | - | - |
| `readlinkat` | POSIX | Missing | - | - |
| `rmdir` | POSIX | Implemented | - | - |
| `setegid` | POSIX | Missing | - | - |
| `seteuid` | POSIX | Missing | - | - |
| `setgid` | POSIX | Missing | - | - |
| `setpgid` | POSIX | Missing | - | - |
| `setregid` | POSIX | Missing | - | - |
| `setreuid` | POSIX | Missing | - | - |
| `setsid` | POSIX | Implemented | - | - |
| `setuid` | POSIX | Missing | - | - |
| `sleep` | POSIX | Missing | - | - |
| `swab` | POSIX | Missing | - | - |
| `symlink` | POSIX | Missing | - | - |
| `symlinkat` | POSIX | Missing | - | - |
| `sync` | POSIX | Implemented | - | - |
| `sysconf` | POSIX | Missing | - | - |
| `tcgetpgrp` | POSIX | Missing | - | - |
| `tcsetpgrp` | POSIX | Missing | - | - |
| `truncate` | POSIX | Implemented | - | - |
| `unlink` | POSIX | Implemented | - | - |
| `unlinkat` | POSIX | Missing | - | - |
| `usleep` | POSIX | Missing | - | - |
| `write` | POSIX | Implemented | `std.arch.io.write` | - |

### `<wchar.h>`

| Function | Standard | Status | Stella Target | Notes |
| --- | --- | --- | --- | --- |
| `btowc` | C23 | Implemented | - | - |
| `fgetwc` | C23 | Missing | - | - |
| `fgetws` | C23 | Missing | - | - |
| `fputwc` | C23 | Missing | - | - |
| `fputws` | C23 | Missing | - | - |
| `fwide` | C23 | Missing | - | - |
| `getwc` | C23 | Missing | - | - |
| `getwchar` | C23 | Missing | - | - |
| `mbrlen` | C23 | Implemented | - | - |
| `mbrtowc` | C23 | Implemented | - | - |
| `mbsinit` | C23 | Implemented | - | - |
| `mbsnrtowcs` | C23 | Implemented | - | - |
| `mbsrtowcs` | C23 | Implemented | - | - |
| `putwc` | C23 | Missing | - | - |
| `putwchar` | C23 | Missing | - | - |
| `swprintf` | C23 | Missing | - | - |
| `ungetwc` | C23 | Missing | - | - |
| `vswprintf` | C23 | Missing | - | - |
| `wcpcpy` | C23 | Implemented | - | - |
| `wcpncpy` | C23 | Implemented | - | - |
| `wcrtomb` | C23 | Implemented | - | - |
| `wcscasecmp` | POSIX | Implemented | - | - |
| `wcscat` | C23 | Implemented | - | - |
| `wcschr` | C23 | Implemented | - | - |
| `wcscmp` | C23 | Implemented | - | - |
| `wcscoll` | C23 | Implemented | - | - |
| `wcscpy` | C23 | Implemented | - | - |
| `wcscspn` | C23 | Implemented | - | - |
| `wcsdup` | C23 | Implemented | - | - |
| `wcslcat` | C23 | Implemented | - | - |
| `wcslcpy` | C23 | Implemented | - | - |
| `wcslen` | C23 | Implemented | - | - |
| `wcsncasecmp` | POSIX | Implemented | - | - |
| `wcsncat` | C23 | Implemented | - | - |
| `wcsncmp` | C23 | Implemented | - | - |
| `wcsncpy` | C23 | Implemented | - | - |
| `wcsnlen` | C23 | Implemented | - | - |
| `wcsnrtombs` | C23 | Implemented | - | - |
| `wcspbrk` | C23 | Implemented | - | - |
| `wcsrchr` | C23 | Implemented | - | - |
| `wcsrtombs` | C23 | Implemented | - | - |
| `wcsspn` | C23 | Implemented | - | - |
| `wcsstr` | C23 | Implemented | - | - |
| `wcstod` | C23 | Implemented | - | - |
| `wcstof` | C23 | Implemented | - | - |
| `wcstok` | C23 | Implemented | - | - |
| `wcstol` | C23 | Implemented | - | - |
| `wcstold` | C23 | Missing | - | - |
| `wcstoll` | C23 | Implemented | - | - |
| `wcstoul` | C23 | Implemented | - | - |
| `wcstoull` | C23 | Implemented | - | - |
| `wcsxfrm` | C23 | Implemented | - | - |
| `wctob` | C23 | Implemented | - | - |
| `wmemchr` | C23 | Implemented | - | - |
| `wmemcmp` | C23 | Implemented | - | - |
| `wmemcpy` | C23 | Implemented | - | - |
| `wmemmove` | C23 | Implemented | - | - |
| `wmemset` | C23 | Implemented | - | - |

### `<wctype.h>`

| Function | Standard | Status | Stella Target | Notes |
| --- | --- | --- | --- | --- |
| `iswalnum` | C23 | Implemented | - | - |
| `iswalpha` | C23 | Implemented | - | - |
| `iswblank` | C23 | Implemented | - | - |
| `iswcntrl` | C23 | Implemented | - | - |
| `iswctype` | C23 | Implemented | - | - |
| `iswdigit` | C23 | Implemented | - | - |
| `iswgraph` | C23 | Implemented | - | - |
| `iswlower` | C23 | Implemented | - | - |
| `iswprint` | C23 | Implemented | - | - |
| `iswpunct` | C23 | Implemented | - | - |
| `iswspace` | C23 | Implemented | - | - |
| `iswupper` | C23 | Implemented | - | - |
| `iswxdigit` | C23 | Implemented | - | - |
| `towlower` | C23 | Implemented | - | - |
| `towupper` | C23 | Implemented | - | - |
| `wctype` | C23 | Implemented | - | - |
