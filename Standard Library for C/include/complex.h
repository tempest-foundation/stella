#ifndef _STELLALIB_C_COMPLEX_H
#define _STELLALIB_C_COMPLEX_H

#define complex _Complex
#define _Complex_I (__extension__ 1.0iF)
#define I _Complex_I

#ifdef __cplusplus
extern "C" {
#endif

double cabs(double _Complex z);
float cabsf(float _Complex z);
double carg(double _Complex z);
float cargf(float _Complex z);

double cimag(double _Complex z);
float cimagf(float _Complex z);
_Float16 cimagf16(_Float16 _Complex z);

double creal(double _Complex z);
float crealf(float _Complex z);
_Float16 crealf16(_Float16 _Complex z);

double _Complex conj(double _Complex z);
float _Complex conjf(float _Complex z);
_Float16 _Complex conjf16(_Float16 _Complex z);

double _Complex cproj(double _Complex z);
float _Complex cprojf(float _Complex z);
_Float16 _Complex cprojf16(_Float16 _Complex z);

#ifdef __cplusplus
}
#endif

#endif
