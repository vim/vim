// render.c
screen_T *screen_new(int w, int h);
void screen_free(screen_T *scr);
int sgrid_resize(sgrid_T *grid, int w, int h);
int screen_resize(screen_T *scr, int w, int h);
sgrid_T *sgrid_new(screen_T *scr, sgrid_T *parent, int x, int y, int w, int h, bool empty);
void sgrid_free(sgrid_T *grid);
void sgrid_set_visible(sgrid_T *grid, bool visible);
int sgrid_puts_len(sgrid_T *grid, int x, int y, char_u *s, int len, int attr);
int sgrid_puts(sgrid_T *grid, int x, int y, char_u *s, int attr);
void sgrid_set_position(sgrid_T *grid, int x, int y);
void sgrid_get_position(sgrid_T *grid, int *x, int *y);
int screen_redraw(screen_T *scr);
// vim: ft=c
