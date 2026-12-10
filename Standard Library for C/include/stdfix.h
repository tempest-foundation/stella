#ifndef _STELLALIB_C_STDFIX_H
#define _STELLALIB_C_STDFIX_H

#include <stdint.h>

#ifndef fract
#define fract _Fract
#endif
#ifndef accum
#define accum _Accum
#endif
#ifndef sat
#define sat _Sat
#endif

typedef int8_t int_hr_t;
typedef int16_t int_r_t;
typedef int32_t int_lr_t;
typedef int16_t int_hk_t;
typedef int32_t int_k_t;
typedef int64_t int_lk_t;

typedef uint8_t uint_uhr_t;
typedef uint16_t uint_ur_t;
typedef uint32_t uint_ulr_t;
typedef uint16_t uint_uhk_t;
typedef uint32_t uint_uk_t;
typedef uint64_t uint_ulk_t;

#ifdef __cplusplus
extern "C" {
#endif

short _Fract abshr(short _Fract f);
_Fract absr(_Fract f);
long _Fract abslr(long _Fract f);
short _Accum abshk(short _Accum f);
_Accum absk(_Accum f);
long _Accum abslk(long _Accum f);

short _Fract roundhr(short _Fract f, int n);
_Fract roundr(_Fract f, int n);
long _Fract roundlr(long _Fract f, int n);
short _Accum roundhk(short _Accum f, int n);
_Accum roundk(_Accum f, int n);
long _Accum roundlk(long _Accum f, int n);
unsigned short _Fract rounduhr(unsigned short _Fract f, int n);
unsigned _Fract roundur(unsigned _Fract f, int n);
unsigned long _Fract roundulr(unsigned long _Fract f, int n);
unsigned short _Accum rounduhk(unsigned short _Accum f, int n);
unsigned _Accum rounduk(unsigned _Accum f, int n);
unsigned long _Accum roundulk(unsigned long _Accum f, int n);

int countlshr(short _Fract f);
int countlsr(_Fract f);
int countlslr(long _Fract f);
int countlshk(short _Accum f);
int countlsk(_Accum f);
int countlslk(long _Accum f);
int countlsuhr(unsigned short _Fract f);
int countlsur(unsigned _Fract f);
int countlsulr(unsigned long _Fract f);
int countlsuhk(unsigned short _Accum f);
int countlsuk(unsigned _Accum f);
int countlsulk(unsigned long _Accum f);

int_hr_t bitshr(short _Fract f);
int_r_t bitsr(_Fract f);
int_lr_t bitslr(long _Fract f);
int_hk_t bitshk(short _Accum f);
int_k_t bitsk(_Accum f);
int_lk_t bitslk(long _Accum f);
uint_uhr_t bitsuhr(unsigned short _Fract f);
uint_ur_t bitsur(unsigned _Fract f);
uint_ulr_t bitsulr(unsigned long _Fract f);
uint_uhk_t bitsuhk(unsigned short _Accum f);
uint_uk_t bitsuk(unsigned _Accum f);
uint_ulk_t bitsulk(unsigned long _Accum f);

short _Fract hrbits(int_hr_t n);
_Fract rbits(int_r_t n);
long _Fract lrbits(int_lr_t n);
short _Accum hkbits(int_hk_t n);
_Accum kbits(int_k_t n);
long _Accum lkbits(int_lk_t n);
unsigned short _Fract uhrbits(uint_uhr_t n);
unsigned _Fract urbits(uint_ur_t n);
unsigned long _Fract ulrbits(uint_ulr_t n);
unsigned short _Accum uhkbits(uint_uhk_t n);
unsigned _Accum ukbits(uint_uk_t n);
unsigned long _Accum ulkbits(uint_ulk_t n);

int mulir(int i, _Fract x);
long int mulilr(long int i, long _Fract x);
int mulik(int i, _Accum x);
long int mulilk(long int i, long _Accum x);
unsigned int muliur(unsigned int i, unsigned _Fract x);
unsigned long int muliulr(unsigned long int i, unsigned long _Fract x);
unsigned int muliuk(unsigned int i, unsigned _Accum x);
unsigned long int muliulk(unsigned long int i, unsigned long _Accum x);

int divir(int i, _Fract x);
long int divilr(long int i, long _Fract x);
int divik(int i, _Accum x);
long int divilk(long int i, long _Accum x);
unsigned int diviur(unsigned int i, unsigned _Fract x);
unsigned long int diviulr(unsigned long int i, unsigned long _Fract x);
unsigned int diviuk(unsigned int i, unsigned _Accum x);
unsigned long int diviulk(unsigned long int i, unsigned long _Accum x);

_Fract rdivi(int i, int j);
long _Fract lrdivi(long int i, long int j);
_Accum kdivi(int i, int j);
long _Accum lkdivi(long int i, long int j);
unsigned _Fract urdivi(unsigned int i, unsigned int j);
unsigned long _Fract ulrdivi(unsigned long int i, unsigned long int j);
unsigned _Accum ukdivi(unsigned int i, unsigned int j);
unsigned long _Accum ulkdivi(unsigned long int i, unsigned long int j);

int idivr(_Fract x, _Fract y);
long int idivlr(long _Fract x, long _Fract y);
int idivk(_Accum x, _Accum y);
long int idivlk(long _Accum x, long _Accum y);
unsigned int idivur(unsigned _Fract x, unsigned _Fract y);
unsigned long int idivulr(unsigned long _Fract x, unsigned long _Fract y);
unsigned int idivuk(unsigned _Accum x, unsigned _Accum y);
unsigned long int idivulk(unsigned long _Accum x, unsigned long _Accum y);

unsigned short _Fract sqrtuhr(unsigned short _Fract x);
unsigned _Fract sqrtur(unsigned _Fract x);
unsigned long _Fract sqrtulr(unsigned long _Fract x);
unsigned short _Accum sqrtuhk(unsigned short _Accum x);
unsigned _Accum sqrtuk(unsigned _Accum x);
unsigned long _Accum sqrtulk(unsigned long _Accum x);
unsigned short _Accum uhksqrtus(unsigned short x);
unsigned _Accum uksqrtui(unsigned int x);

short _Accum exphk(short _Accum x);
_Accum expk(_Accum x);
unsigned short _Accum expuhk(unsigned short _Accum x);
unsigned _Accum expuk(unsigned _Accum x);

#ifdef __cplusplus
}
#endif

#endif
