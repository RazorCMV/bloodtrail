// Deleting, for macOS and Linux. The only code in the program that removes files, one at a time and only
// after a yes in the window. It walks from the folder to the file step by step and never through a link.
#include <dirent.h>
#include <errno.h>
#include <fcntl.h>
#include <limits.h>
#include <stdint.h>
#include <stdlib.h>
#include <string.h>
#include <sys/stat.h>
#include <time.h>
#include <unistd.h>

// Seconds since the file was last read or changed in any way. A time in the future counts as just now.
// Reading a folder does not count: looking for old files does that too.
static uint64_t bt_age(const struct stat *s) {
    time_t last = s->st_mtime > s->st_ctime ? s->st_mtime : s->st_ctime, now = time(NULL);
    if (S_ISREG(s->st_mode) && s->st_atime > last) last = s->st_atime;
    return last <= 0 || last >= now ? 0 : (uint64_t)(now - last);
}

// Changes whenever a file is written to, made longer or shorter, or given back an older date.
static uint64_t bt_stamp(const struct stat *s) {
#ifdef __APPLE__
    const struct timespec t = s->st_ctimespec;
#else
    const struct timespec t = s->st_ctim;
#endif
    return ((uint64_t)t.tv_sec * 1000000000ull + (uint64_t)t.tv_nsec) ^ (uint64_t)s->st_size;
}

// The true address of a folder that is not itself a link.
uint64_t bt_real(const uint8_t *p, size_t n, uint8_t *out, size_t cap) {
    char c[PATH_MAX], r[PATH_MAX]; struct stat s;
    if (!cpath(p, n, c) || lstat(c, &s) != 0 || !S_ISDIR(s.st_mode) || !realpath(c, r)) return 0;
    size_t k = strlen(r); if (k > cap) return 0;
    memcpy(out, r, k); return k;
}

// Opens the folder that holds `path` under `root`, and points `last` at the name in it. -1 if anything is not as listed.
static int bt_step_down(const uint8_t *root, size_t rn, char *path, char **last, dev_t *dev) {
    char c[PATH_MAX], r[PATH_MAX]; struct stat s;
    // The folder must still be at its true address, on the same disk all the way down.
    if (!cpath(root, rn, c) || !realpath(c, r) || strcmp(c, r) != 0 || !c[1]) return -1;
    int d = open(c, O_RDONLY | O_DIRECTORY | O_NOFOLLOW | O_CLOEXEC); if (d < 0) return -1;
    if (fstat(d, &s) != 0) { close(d); return -1; }
    *dev = s.st_dev;
    for (char *at = path;;) {
        char *next = strchr(at, '/'); if (next) *next = 0;
        if (!*at || !strcmp(at, ".") || !strcmp(at, "..")) { close(d); return -1; }
        if (!next) { *last = at; return d; }
        int in = openat(d, at, O_RDONLY | O_DIRECTORY | O_NOFOLLOW | O_CLOEXEC); close(d); if (in < 0) return -1;
        if (fstat(in, &s) != 0 || s.st_dev != *dev) { close(in); return -1; }
        d = in; at = next + 1;
    }
}

// Whether the system would let `last` go from the folder `d`: write access, and no lock on either of them.
static int bt_may(int d, const char *last, const struct stat *s) {
    if (faccessat(d, ".", W_OK | X_OK, 0) != 0) return 0;
#ifdef __APPLE__
    struct stat up; if (fstat(d, &up) != 0 || ((up.st_flags | s->st_flags) & (UF_IMMUTABLE | UF_APPEND | SF_IMMUTABLE | SF_APPEND))) return 0;
    // Also asks the access lists, which can forbid deleting alone.
    return faccessat(d, last, _DELETE_OK, 0) == 0;
#else
    (void)s; struct statx a, b; const uint64_t lock = STATX_ATTR_IMMUTABLE | STATX_ATTR_APPEND;
    if (statx(d, "", AT_EMPTY_PATH, STATX_TYPE, &a) != 0 || statx(d, last, AT_SYMLINK_NOFOLLOW, STATX_TYPE, &b) != 0) return errno == ENOSYS;
    return !((a.stx_attributes | b.stx_attributes) & lock);
#endif
}

// Deletes one file if it is still the same plain file, yours, unchanged since `stamp`, and at least `age` seconds old. 1 done, 0 it stays.
// Without `really` it only makes sure that it could. `room` is how much space that makes.
int32_t bt_wipe(const uint8_t *root, size_t rn, const uint8_t *path, size_t n, uint64_t id, uint64_t stamp, uint64_t age, int32_t really, uint64_t *room) {
    char p[PATH_MAX], *last; struct stat s; dev_t dev; *room = 0;
    if (!cpath(path, n, p)) return 0;
    int d = bt_step_down(root, rn, p, &last, &dev); if (d < 0) return 0;
    int ok = fstatat(d, last, &s, AT_SYMLINK_NOFOLLOW) == 0 && S_ISREG(s.st_mode) && s.st_uid == getuid() && s.st_dev == dev
        && id != 0 && (uint64_t)s.st_ino == id && bt_stamp(&s) == stamp && (age == 0 || bt_age(&s) >= age);
    if (ok) ok = really ? unlinkat(d, last, 0) == 0 : bt_may(d, last, &s);
    if (ok && s.st_nlink == 1) *room = (uint64_t)s.st_blocks * 512;
    close(d); return ok;
}

// Removes one folder of yours if it is empty. The system itself refuses one that is not.
// Without `really` it only makes sure that it could once it is empty.
int32_t bt_unfold(const uint8_t *root, size_t rn, const uint8_t *path, size_t n, int32_t really) {
    char p[PATH_MAX], *last; struct stat s; dev_t dev; if (!cpath(path, n, p)) return 0;
    int d = bt_step_down(root, rn, p, &last, &dev); if (d < 0) return 0;
    int ok = fstatat(d, last, &s, AT_SYMLINK_NOFOLLOW) == 0 && S_ISDIR(s.st_mode) && s.st_uid == getuid() && s.st_dev == dev;
    if (ok) ok = really ? unlinkat(d, last, AT_REMOVEDIR) == 0 : bt_may(d, last, &s);
    close(d); return ok;
}

// One open file for the list of `bt_held`: if it lies under `root`, the first name below that is noted, once. 0 if the list is full.
static int bt_note(const char *f, const uint8_t *root, size_t rn, uint8_t *out, size_t cap, size_t *at) {
    size_t k = strlen(f); if (k <= rn || memcmp(f, root, rn) != 0 || f[rn] != '/') return 1;
    const char *end = strchr(f + rn + 1, '/'); if (end) k = (size_t)(end - f);
    for (size_t i = 0; i < *at; i += strlen((char *)out + i) + 1) if (strlen((char *)out + i) == k && !memcmp(out + i, f, k)) return 1;
    if (*at + k + 1 > cap) return 0;
    memcpy(out + *at, f, k); out[*at + k] = 0; *at += k + 1; return 1;
}
