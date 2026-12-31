/* DEBT-037: force a real libm call independently of the VM and FFI. */
#include <math.h>
#include <stdio.h>
int main(void) {
  volatile double x = 0.0;
  double y = sin(x);
  printf("sin(0) = %a\n", y);
  return y != 0.0;
}
