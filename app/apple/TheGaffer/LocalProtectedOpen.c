#include "LocalProtectedOpen.h"
#include <TargetConditionals.h>
#include <fcntl.h>
#include <errno.h>
int gaffer_open_protected(const char *path, int flags, int protection_class, mode_t mode) {
#if TARGET_OS_IOS
    return open_dprotected_np(path, flags, protection_class, 0, mode);
#else
    (void)path; (void)flags; (void)protection_class; (void)mode;
    errno = ENOTSUP;
    return -1;
#endif
}
