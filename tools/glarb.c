/*
 * glarb.c -- fills the jump table of glarb-stubs.S at load time.
 *
 * libglarb.so is preloaded into Speed Dreams (racesim-session sets
 * LD_PRELOAD), so its symbols are global and satisfy the renderer module
 * when the game dlopen()s it.
 *
 * libglvnd's eglGetProcAddress returns a dispatch stub for any "gl" name
 * without a display or a current context; the stub reaches Mesa's function
 * once a context is current. A name nobody knows gets a stub that does
 * nothing, so an unsupported call is harmless rather than a jump to 0.
 */
#include <EGL/egl.h>
#include <stdio.h>

struct glarb_entry {
	const char *name;
	void (**ptr)(void);
};

extern struct glarb_entry __start_glarb_tab[];
extern struct glarb_entry __stop_glarb_tab[];

static void glarb_missing(void)
{
}

__attribute__((constructor))
static void glarb_init(void)
{
	struct glarb_entry *e;

	for (e = __start_glarb_tab; e < __stop_glarb_tab; e++) {
		*e->ptr = eglGetProcAddress(e->name);
		if (!*e->ptr) {
			fprintf(stderr, "glarb: %s not resolved\n", e->name);
			*e->ptr = glarb_missing;
		}
	}
}
