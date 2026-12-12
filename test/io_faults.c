#include <stdlib.h>
#include <unistd.h>
#include <errno.h>
#include <string.h>
#include <sys/uio.h>
#include <limits.h>
#include <sys/mman.h>

/* Catch a negative line length before it reaches libc. */
static void*
checked_search(const void *p, int c, size_t len)
{
  if (len > INT_MAX) _exit(90);
  return memchr(p, c, len);
}

/* Interrupt once, then stop inside the payload and at the newline boundary. */
static ssize_t
short_write(int fd, const struct iovec *iov, int count)
{
  static int interrupted;
  if (getenv("TEST_EINTR") && !interrupted++) {
    errno = EINTR;
    return -1;
  }
  while (count && !iov->iov_len) { iov++; count--; }
  if (!count) return 0;
  return write(fd, iov->iov_base, iov->iov_len > 2 ? 2 : iov->iov_len);
}

#define mmap(...) (getenv("TEST_NO_MMAP") ? MAP_FAILED : mmap(__VA_ARGS__))
#define memchr checked_search
#define writev short_write
#define epoll_ctl unexpected_poll
#include "../src/io.c"

/* Regular files must not be registered with epoll, even when mmap fails. */
int
unexpected_poll(int epfd, int op, int fd, struct epoll_event *event)
{
  _exit(91);
}
