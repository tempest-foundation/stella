#ifndef _STELLALIB_C_SYS_IOCTL_H
#define _STELLALIB_C_SYS_IOCTL_H

#ifdef __cplusplus
extern "C" {
#endif

int ioctl(int fd, unsigned long request, ...);

#ifdef __cplusplus
}
#endif

#endif
