#include <stdint.h>
#include <stddef.h>
int32_t bt_memory(uint64_t *, uint64_t *);
int32_t bt_cpu(uint64_t *, uint64_t *, uint64_t *);
int32_t bt_disk(uint64_t *, uint64_t *);
int64_t bt_procs(uint64_t *, size_t);
int64_t bt_tcp(uint32_t, uint8_t *, size_t);
