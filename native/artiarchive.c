/* What arti-archive adds to libarchive: the bytes of the names that say nothing about their encoding, and a locale
 * with UTF-8 while the library works. It is compiled into the same library, with the private headers of this version. */
#include "archive_platform.h"

#include <stddef.h>

#include "archive.h"
#include "archive_entry.h"
#include "archive_entry_private.h"

#ifndef _WIN32
#include <locale.h>
#if defined(__APPLE__)
#include <xlocale.h>
#endif
#include <pthread.h>
#endif

/* The name, when the archive had it as bytes of an encoding that it does not name, as old ZIP files do. NULL when
 * only the library knows it, and archive_entry_*_utf8 have the name then. What: 0 the name, 1 what a symbolic link
 * points to, 2 the file that this entry is another name of. */
const char *arti_archive_raw_name(struct archive_entry *entry, int what)
{
	struct archive_mstring *name = &entry->ae_pathname;

	if (what != 0) {
		if (!(entry->ae_set & (what == 1 ? AE_SET_SYMLINK : AE_SET_HARDLINK)))
			return NULL;
		name = &entry->ae_linkname;
	}
	/* On Windows the library also makes UTF-16 of these bytes, one letter of each. What it could read is there only as
	 * UTF-16. On other systems the bytes can also be UTF-8 that it made itself. */
	if (!(name->aes_set & AES_SET_MBS))
		return NULL;
	return name->aes_mbs.s;
}

#ifdef _WIN32

/* Here the library works with UTF-16, whatever the locale is. */
void *arti_archive_enter(void)
{
	return NULL;
}

void arti_archive_leave(void *before)
{
	(void)before;
}

#else

static locale_t utf8;
static pthread_once_t once = PTHREAD_ONCE_INIT;

static void find_utf8(void)
{
	static const char *const names[] = { "C.UTF-8", "C.utf8", "en_US.UTF-8", "UTF-8", "ko_KR.UTF-8", "" };
	size_t i;

	for (i = 0; utf8 == (locale_t)0 && i < sizeof(names) / sizeof(names[0]); i++)
		utf8 = newlocale(LC_CTYPE_MASK, names[i], (locale_t)0);
}

/* Libarchive cannot convert a name that is not ASCII in the locale "C", in which programs in Pascal run. This changes
 * the locale of this thread only. Give the result to arti_archive_leave. */
void *arti_archive_enter(void)
{
	pthread_once(&once, find_utf8);
	return utf8 == (locale_t)0 ? NULL : (void *)uselocale(utf8);
}

void arti_archive_leave(void *before)
{
	if (before != NULL)
		uselocale((locale_t)before);
}

#endif
