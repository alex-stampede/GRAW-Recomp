// GRAW host: whether host memory can be read without faulting, for the diagnostic hooks that
// follow guest pointers (a register can hold a float or a stale value that points at unmapped
// guest memory). Windows asks VirtualQuery. macOS and Linux probe one byte per page
// through the kernel so an unmapped range does not fault the host.
#pragma once

#include <cstddef>
#include <cstdint>

#if defined(_WIN32)
#ifndef WIN32_LEAN_AND_MEAN
#define WIN32_LEAN_AND_MEAN
#endif
#include <windows.h>
#elif defined(__APPLE__)
#include <mach/mach.h>
#include <mach/mach_vm.h>
#include <unistd.h>
#else
#include <sys/uio.h>
#include <unistd.h>
#endif

namespace graw {

inline bool HostReadable(const void* start, size_t n) {
  const uint8_t* p = static_cast<const uint8_t*>(start);
  const uint8_t* end = p + n;
#if defined(_WIN32)
  while (p < end) {
    MEMORY_BASIC_INFORMATION info;
    if (!VirtualQuery(p, &info, sizeof(info)) || info.State != MEM_COMMIT ||
        (info.Protect & (PAGE_NOACCESS | PAGE_GUARD)) || info.Protect == 0) {
      return false;
    }
    p = static_cast<const uint8_t*>(info.BaseAddress) + info.RegionSize;
  }
  return true;
#else
  static const uintptr_t page = uintptr_t(sysconf(_SC_PAGESIZE));
  while (p < end) {
    uint8_t byte;
#if defined(__APPLE__)
    mach_vm_size_t bytes_read = 0;
    if (mach_vm_read_overwrite(mach_task_self(), reinterpret_cast<mach_vm_address_t>(p), 1,
                               reinterpret_cast<mach_vm_address_t>(&byte),
                               &bytes_read) != KERN_SUCCESS || bytes_read != 1) {
      return false;
    }
#else
    static const pid_t self = getpid();
    iovec local{&byte, 1}, remote{const_cast<uint8_t*>(p), 1};
    if (process_vm_readv(self, &local, 1, &remote, 1, 0) != 1) return false;
#endif
    p = reinterpret_cast<const uint8_t*>((uintptr_t(p) | (page - 1)) + 1);
  }
  return true;
#endif
}

}  // namespace graw
