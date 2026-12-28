/* c_xattr.c -- the one place where the platforms' extended-attribute calls
   differ, hidden from the Ada above it (framework.md 4.1, 5.1).

   Linux and Solaris have getxattr/setxattr with a flags argument; the BSDs
   and macOS spell it differently, and macOS adds position and options
   arguments. Each is wrapped here so that File_Attributes sees one pair of
   functions: a length or 0 for absent, and 0 for a successful write.

   Written by Claude (Opus 5) for the zOS-clones project, 27 December 2026. */

#include <string.h>
#include <errno.h>

/* Linux calls it ENODATA, the BSDs and macOS ENOATTR. */
#ifndef ENOATTR
#define ENOATTR ENODATA
#endif
#ifndef ENODATA
#define ENODATA ENOATTR
#endif

#if defined(__linux__)
#include <sys/xattr.h>
#define ZC_GET(p, n, b, s) getxattr((p), (n), (b), (size_t)(s))
#define ZC_SET(p, n, v, s) setxattr((p), (n), (v), (size_t)(s), 0)
#elif defined(__APPLE__)
#include <sys/xattr.h>
#define ZC_GET(p, n, b, s) getxattr((p), (n), (b), (size_t)(s), 0, 0)
#define ZC_SET(p, n, v, s) setxattr((p), (n), (v), (size_t)(s), 0, 0)
#elif defined(__FreeBSD__) || defined(__NetBSD__) || defined(__OpenBSD__)
#include <sys/extattr.h>
/* The BSDs take the namespace as an argument instead of a prefix on the
   name, so "user.x" arrives here and the prefix is stepped over. */
static const char *zc_strip (const char *name)
{
  return strncmp (name, "user.", 5) == 0 ? name + 5 : name;
}
#define ZC_GET(p, n, b, s) \
  extattr_get_file ((p), EXTATTR_NAMESPACE_USER, zc_strip (n), (b), (size_t)(s))
#define ZC_SET(p, n, v, s) \
  extattr_set_file ((p), EXTATTR_NAMESPACE_USER, zc_strip (n), (v), (size_t)(s))
#else
/* A platform we have not taught yet: no extended attributes, which the
   package already treats as ordinary. */
#define ZC_GET(p, n, b, s) (-1)
#define ZC_SET(p, n, v, s) (-1)
#endif

int zc_xattr_get (const char *path, const char *name, char *buffer, int size)
{
  long got = (long) ZC_GET (path, name, buffer, size);
  if (got < 0)
    {
      /* Absent, or a file system that carries none: not an error here. */
      if (errno == ENOATTR || errno == ENODATA || errno == ENOTSUP)
        return 0;
      return -1;
    }
  return (int) got;
}

int zc_xattr_set (const char *path, const char *name,
                  const char *value, int size)
{
  long done = (long) ZC_SET (path, name, value, size);
  return done < 0 ? -1 : 0;
}
