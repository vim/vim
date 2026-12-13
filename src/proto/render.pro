// render.c
screen_T *screen_create(int rows, int cols);
void screen_free(screen_T *scr);
int screen_resize(screen_T *scr, int rows, int cols);
int screen_redraw(screen_T *scr);
sgrid_T *sgrid_create(screen_T *scr, int row, int col, int rows, int cols);
void sgrid_free(sgrid_T *grid);
int sgrid_resize(sgrid_T *grid, int rows, int cols);
void sgrid_set_position(sgrid_T *grid, int row, int col);
int sgrid_puts_len(sgrid_T *grid, int x, int y, char_u *s, int len, int attr);
int sgrid_puts(sgrid_T *grid, int x, int y, char_u *s, int attr);
// vim: ft=c
