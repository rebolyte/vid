#include <sys/utsname.h>
#include <sys/sysctl.h>
#include <stdint.h>
#include <stdio.h>
#include <unistd.h>

int host_summary(char *out, size_t cap) {
    struct utsname host;
    uint64_t memory;
    size_t len = sizeof memory;
    if (uname(&host) || sysctlbyname("hw.memsize", &memory, &len, NULL, 0)) return -1;
    return snprintf(out, cap, "Kernel     %s %s\nArchitecture     %s\nLogical CPUs     %ld\nPhysical memory     %llu GiB",
                    host.sysname, host.release, host.machine, sysconf(_SC_NPROCESSORS_ONLN),
                    (unsigned long long)(memory >> 30));
}
