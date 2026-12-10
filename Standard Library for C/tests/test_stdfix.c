#include <stdbool.h>
#include <stdfix.h>
#include <stdio.h>

static int check(bool cond) {
	return cond ? 0 : 1;
}

int main(void) {
	int fails = 0;

	fails += check(abshr(-0.5HR) == 0.5HR);
	fails += check(absr(-0.25R) == 0.25R);
	fails += check(absk(-12.5K) == 12.5K);
	fails += check(abslk(-100.25LK) == 100.25LK);

	fails += check(bitsr(rbits(1234)) == 1234);
	fails += check(bitsk(kbits(-5678)) == -5678);
	fails += check(bitsuk(ukbits(9999U)) == 9999U);

	fails += check(countlsr(0.5R) == 0);
	fails += check(countlsur(0.5UR) == 0);

	fails += check(roundk(1.75K, 0) == 2.0K);
	fails += check(rounduk(2.25UK, 0) == 2.0UK);

	fails += check(mulik(4, 2.5K) == 10);
	fails += check(divik(10, 2.5K) == 4);
	fails += check(kdivi(5, 2) == 2.5K);
	fails += check(idivk(7.5K, 2.5K) == 3);

	fails += check(sqrtuk(4.0UK) == 2.0UK);
	fails += check(uksqrtui(9U) == 3.0UK);

	puts("stellalib-c test_stdfix: ok");
	return fails == 0 ? 0 : 1;
}
