#undef assert

#if !defined(__cplusplus) && (!defined(__STDC_VERSION__) || __STDC_VERSION__ < 202311L)
#ifndef static_assert
#define static_assert _Static_assert
#endif
#endif

#ifdef NDEBUG

#define assert(ignore) ((void)0)

#else

#ifdef __cplusplus
extern "C" {
#endif

[[noreturn]] void __assert_fail(const char *assertion, const char *file,
                                unsigned int line, const char *function);

#ifdef __cplusplus
}
#endif

#define assert(expr) \
	((expr) ? (void)0 : __assert_fail(#expr, __FILE__, __LINE__, __func__))

#endif
