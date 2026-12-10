#ifndef _STELLALIB_C_SEARCH_H
#define _STELLALIB_C_SEARCH_H

#include <stddef.h>

typedef enum {
	FIND,
	ENTER
} ACTION;

typedef struct entry {
	char *key;
	void *data;
} ENTRY;

struct hsearch_data {
	void *table;
	unsigned int size;
	unsigned int filled;
};

typedef enum {
	preorder,
	postorder,
	endorder,
	leaf
} VISIT;

struct qelem {
	struct qelem *q_forw;
	struct qelem *q_back;
};

#ifdef __cplusplus
extern "C" {
#endif

void insque(void *elem, void *prev);
void remque(void *elem);

void *lfind(const void *key, const void *base, size_t *nmemb, size_t size,
	int (*compar)(const void *, const void *));
void *lsearch(const void *key, void *base, size_t *nmemb, size_t size,
	int (*compar)(const void *, const void *));

int hcreate(size_t nel);
ENTRY *hsearch(ENTRY item, ACTION action);
void hdestroy_r(struct hsearch_data *htab);

void *tsearch(const void *key, void **rootp, int (*compar)(const void *, const void *));
void *tfind(const void *key, void *const *rootp, int (*compar)(const void *, const void *));
void *tdelete(const void *restrict key, void **restrict rootp,
	int (*compar)(const void *, const void *));
void twalk(const void *root, void (*action)(const void *nodep, VISIT which, int depth));

#ifdef __cplusplus
}
#endif

#endif
