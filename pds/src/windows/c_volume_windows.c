/*  c_volume_windows.c -- the volume's units, asked for through the system's
    own headers.

    The Ada body used to declare STORAGE_PROPERTY_QUERY and
    STORAGE_ACCESS_ALIGNMENT_DESCRIPTOR itself and write
    IOCTL_STORAGE_QUERY_PROPERTY as 16#2D1400#, which is what
    CTL_CODE (IOCTL_STORAGE_BASE, 0x500, METHOD_BUFFERED, FILE_ANY_ACCESS)
    comes to today. That is a transcription of winioctl.h, and a
    transcription is a copy that nothing keeps in step (Shmuel, 28 December
    2026: "use official copy, header and macro files rather than magic
    numbers"). Here the header composes the code and lays out the
    structures, as it does for every other program on the system.

    Both functions take the path in UTF-8, as the POSIX pair beside them do,
    so that the Ada side imports the same two names on either platform.

    Written by Claude (Opus 5) for the zOS-clones project, 28 December 2026.  */

#include <windows.h>
#include <winioctl.h>
#include <stddef.h>

/*  The path as wide characters, in a buffer the caller frees. NULL where the
    conversion fails or there is no memory.  */
static wchar_t *wide_of (const char *path)
{
  int count;
  wchar_t *wide;

  if (path == NULL)
    return NULL;

  count = MultiByteToWideChar (CP_UTF8, 0, path, -1, NULL, 0);
  if (count <= 0)
    return NULL;

  wide = (wchar_t *) malloc ((size_t) count * sizeof (wchar_t));
  if (wide == NULL)
    return NULL;

  if (MultiByteToWideChar (CP_UTF8, 0, path, -1, wide, count) <= 0)
    {
      free (wide);
      return NULL;
    }

  return wide;
}

/*  The file system's allocation unit: sectors per cluster times the octets
    per sector the volume presents, which is what GetDiskFreeSpaceW reports
    for the volume holding the path. 0 where either call fails.  */

long zc_cluster_octets (const char *path)
{
  wchar_t *wide = wide_of (path);
  wchar_t mount[MAX_PATH];
  DWORD sectors_per_cluster = 0;
  DWORD octets_per_sector = 0;
  DWORD free_clusters = 0;
  DWORD total_clusters = 0;
  long answer = 0;

  if (wide == NULL)
    return 0;

  if (GetVolumePathNameW (wide, mount, MAX_PATH)
      && GetDiskFreeSpaceW (mount, &sectors_per_cluster, &octets_per_sector,
                            &free_clusters, &total_clusters))
    answer = (long) sectors_per_cluster * (long) octets_per_sector;

  free (wide);
  return answer;
}

/*  What the device itself reads and writes, which GetDiskFreeSpaceW does not
    report: on an Advanced Format disk the device writes 4096 octets while
    the volume presents 512. The handle is opened with no access rights at
    all, which asks about the device without asking to read it and so needs
    no privilege. 0 where there is no device to ask -- a network share, or a
    driver that does not answer the alignment query.  */

long zc_physical_sector (const char *path)
{
  wchar_t *wide = wide_of (path);
  wchar_t mount[MAX_PATH];
  wchar_t device[8];
  HANDLE volume;
  STORAGE_PROPERTY_QUERY query;
  STORAGE_ACCESS_ALIGNMENT_DESCRIPTOR alignment;
  DWORD returned = 0;
  long answer = 0;

  if (wide == NULL)
    return 0;

  if (!GetVolumePathNameW (wide, mount, MAX_PATH)
      || mount[0] == L'\0' || mount[1] != L':')
    {
      free (wide);
      return 0;                 /*  a share, which has no local device  */
    }

  /*  \\.\C: -- the volume as a device, without the trailing backslash a
      mount point carries.  */
  device[0] = L'\\'; device[1] = L'\\'; device[2] = L'.'; device[3] = L'\\';
  device[4] = mount[0]; device[5] = L':'; device[6] = L'\0';

  volume = CreateFileW (device, 0,
                        FILE_SHARE_READ | FILE_SHARE_WRITE,
                        NULL, OPEN_EXISTING, 0, NULL);
  free (wide);

  if (volume == INVALID_HANDLE_VALUE)
    return 0;

  memset (&query, 0, sizeof query);
  memset (&alignment, 0, sizeof alignment);
  query.PropertyId = StorageAccessAlignmentProperty;
  query.QueryType  = PropertyStandardQuery;

  if (DeviceIoControl (volume, IOCTL_STORAGE_QUERY_PROPERTY,
                       &query, (DWORD) sizeof query,
                       &alignment, (DWORD) sizeof alignment,
                       &returned, NULL))
    answer = (long) alignment.BytesPerPhysicalSector;

  CloseHandle (volume);
  return answer;
}
