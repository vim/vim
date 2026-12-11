// render.c
screen_T *screen_new(int w, int h);
void screen_free(screen_T *scr);
int screen_resize(screen_T *scr, int w, int h);
sgrid_T *screen_get_toplevel(screen_T *scr);
sgrid_T *sgrid_new(screen_T *scr, sgrid_T *parent, int x, int y, int w, int h);
void sgrid_free(sgrid_T *grid);
int sgrid_puts_len(sgrid_T *grid, int x, int y, char_u *s, int len, int attr);
int screen_redraw(screen_T *scr);
// vim: ft=c
