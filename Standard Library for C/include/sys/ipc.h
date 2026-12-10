#ifndef _STELLALIB_C_SYS_IPC_H
#define _STELLALIB_C_SYS_IPC_H

typedef int key_t;

#ifdef __cplusplus
extern "C" {
#endif

key_t ftok(const char *pathname, int proj_id);

#ifdef __cplusplus
}
#endif

#endif
