#ifndef GAFFER_LOCAL_PROTECTED_OPEN_H
#define GAFFER_LOCAL_PROTECTED_OPEN_H
#include <sys/types.h>
/* Fixed ABI wrapper: class is obtained from the verified Complete-protected native root. */
int gaffer_open_protected(const char *path, int flags, int protection_class, mode_t mode);
#endif
