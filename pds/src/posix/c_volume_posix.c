/* c_volume.c -- the device's own sector size, POSIX side.
   Part of the operating-system layer (framework.md 4.1, 5.1).

   A sector is the smallest unit the device reads or writes, fixed by the
   device and never stated by a caller (Shmuel, 28 December 2026). statvfs
   does not report it: f_bsize and f_frsize are the file system's, and the
   512 octets POSIX counts st_blocks in are an accounting unit, not a
   medium's. On an Advanced Format disk the two differ -- 512e presents 512
   octets while writing 4096 -- so the figure has to come from the device,
   and "Report the device's sector" is his ruling of that day.

   Where it does not come, this returns -1 and the Ada above raises Unknown:
   a volume whose device cannot be asked is a volume with no geometry, which
   the library already reads as "space not modelled". No figure is invented.

   Written by Claude (Opus 5) for the zOS-clones project, 28 December 2026. */

#include <stdio.h>
#include <string.h>
#include <sys/stat.h>
#include <sys/statvfs.h>

#if defined(__linux__)

#include <sys/sysmacros.h>

/* Linux publishes it in sysfs, readable by any user:
   /sys/dev/block/<major>:<minor>/queue/physical_block_size. A partition's
   own directory has no queue/, so the whole disk's, one level up, is read
   instead. A file system with no device behind it -- tmpfs, procfs, an
   overlay -- has major 0 and no such directory: nothing to ask. */
static long zc_read_number (const char *path)
{
  FILE *f = fopen (path, "r");
  long value = -1;
  if (f == NULL)
    return -1;
  if (fscanf (f, "%ld", &value) != 1)
    value = -1;
  fclose (f);
  return value;
}

int zc_physical_sector (const char *path)
{
  struct stat info;
  char where[128];
  long value;

  if (stat (path, &info) != 0)
    return -1;
  if (major (info.st_dev) == 0)        /* no device behind this file system */
    return -1;

  snprintf (where, sizeof where,
            "/sys/dev/block/%u:%u/queue/physical_block_size",
            major (info.st_dev), minor (info.st_dev));
  value = zc_read_number (where);
  if (value <= 0)
    {
      snprintf (where, sizeof where,
                "/sys/dev/block/%u:%u/../queue/physical_block_size",
                major (info.st_dev), minor (info.st_dev));
      value = zc_read_number (where);
    }
  return value > 0 ? (int) value : -1;
}

#elif defined(__APPLE__)

#include <sys/mount.h>
#include <sys/disk.h>
#include <fcntl.h>
#include <unistd.h>

/* macOS: the mounted-from name is the device, and DKIOCGETPHYSICALBLOCKSIZE
   asks it. Opening /dev/diskN usually needs privilege a user program does
   not have, in which case this reports that there is nothing to ask rather
   than guessing; diskutil info shows the same figure for a person who wants
   to check it by hand. Untested: nobody has built this on macOS yet
   (framework.md 9, "Ports", rule 5 -- say who tests it). */
int zc_physical_sector (const char *path)
{
  struct statfs where;
  uint32_t sector = 0;
  int fd, asked;

  if (statfs (path, &where) != 0)
    return -1;
  fd = open (where.f_mntfromname, O_RDONLY);
  if (fd < 0)
    return -1;
  asked = ioctl (fd, DKIOCGETPHYSICALBLOCKSIZE, &sector);
  close (fd);
  if (asked != 0 || sector == 0)
    return -1;
  return (int) sector;
}

#elif defined(__FreeBSD__) || defined(__NetBSD__) || defined(__OpenBSD__)

#include <sys/mount.h>
#include <sys/disk.h>
#include <sys/ioctl.h>
#include <fcntl.h>
#include <unistd.h>

/* The BSDs: DIOCGSTRIPESIZE is the device's own write unit where the device
   reports one, and DIOCGSECTORSIZE the sector it presents. The first is
   asked for and the second is not substituted, for the reason above.
   Untested on these systems. */
int zc_physical_sector (const char *path)
{
  struct statfs where;
  off_t stripe = 0;
  int fd, asked;

  if (statfs (path, &where) != 0)
    return -1;
  fd = open (where.f_mntfromname, O_RDONLY);
  if (fd < 0)
    return -1;
  asked = ioctl (fd, DIOCGSTRIPESIZE, &stripe);
  close (fd);
  if (asked != 0 || stripe <= 0)
    return -1;
  return (int) stripe;
}

#else

/* A system this layer has not been taught: nothing to ask. */
int zc_physical_sector (const char *path)
{
  (void) path;
  return -1;
}

#endif

/*  The file system's allocation unit, from <sys/statvfs.h>, where the
    structure is declared.

    The Ada side used to call statvfs itself and read f_frsize and f_bsize by
    position, with the offsets written down as named constants. Naming an
    offset does not remove the dependency on the layout -- it only labels it
    -- and the layout is the system's to change (Shmuel, 28 December 2026:
    "Wrapping a magic number in a named constant doesn't eliminate the
    dependency. are there C header files for those structures?"). There are,
    so the header does the arithmetic and this returns the one number.

    f_frsize is the fundamental block size, the unit the file system
    allocates in; a system that leaves it 0 reports only f_bsize. Returns 0
    where statvfs fails, or where neither field holds anything.  */

long zc_cluster_octets (const char *path)
{
  struct statvfs info;

  if (path == NULL || statvfs (path, &info) != 0)
    return 0;

  if (info.f_frsize != 0)
    return (long) info.f_frsize;

  return (long) info.f_bsize;
}
