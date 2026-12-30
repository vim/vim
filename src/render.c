/* vi:set ts=8 sts=4 sw=4 noet:
 *
 * VIM - Vi IMproved	by Bram Moolenaar
 *
 * Do ":help uganda"  in Vim to read copying and usage conditions.
 * Do ":help credits" in Vim to see a list of people who contributed.
 * See README.txt for an overview of the Vim source code.
 */

#include "vim.h"

#define GET_CELL(cells, cols, r, c) ((cells) + (r * cols + c))

#define CBUF_LEN 4

typedef struct
{
    union
    {
	char_u	bytes[CBUF_LEN];
	int	intern_idx;
    } c;
    sattr_T	attr;
    unsigned	len : 3;	// If zero, then cell is a space
    unsigned	interned : 1;	// Cell uses an interned string
    unsigned	cont : 1;	// Cell is a continuation of a previous cell.
} scell_T;

struct sgrid_S
{
    screen_T *scr;

    int	row, col; // Position in screen relative to parent
    int	rows, cols;
    int	zindex;

    scell_T *cells; // "rows" * "cols" large

    // First child or NULL, ordered lowest zindex to highest. Currently this is
    // unused, but could be useful for nested UI elements.
    sgrid_T *child;
    sgrid_T *parent; // NULL if none

    sgrid_T *prev;
    sgrid_T *next;
};

typedef struct
{
    char_u *str;
    int next_free;
    int refcount;
} str_slot_T;

typedef struct
{
    garray_T strings;
    int next_free;
} str_pool_T;

struct screen_S
{
    // 2D array of cells that all grids are composited onto
    scell_T *cells;
    int	    rows, cols;
    bool    need_redraw;

    sgrid_T *grids; // Ordered lowest zindex to highest

    str_pool_T pool;
};

static int sgrid_composite(sgrid_T *grid);
static void scell_clear(scell_T *cell, screen_T *scr);
static bool scell_equal(scell_T *cell, scell_T *cmp, screen_T *scr);

    static void
str_pool_init(str_pool_T *pool)
{
    ga_init2(&pool->strings, sizeof(str_slot_T), 16);
    pool->next_free = 0;
}

    static void
str_pool_clear(str_pool_T *pool)
{
    if (pool->strings.ga_data != NULL)
    {
	str_slot_T *slots = pool->strings.ga_data;

	for (int i = 0; i < pool->strings.ga_len; i++)
	    vim_free(slots[i].str);
    }
    ga_clear(&pool->strings);
    pool->next_free = 0;
}

/*
 * Insert a string into the pool, returning the allocated index for it. Takes
 * ownership of the string.
 */
    static int
str_pool_insert(str_pool_T *pool, char_u *str)
{
    int idx = pool->next_free;
    if (pool->next_free == pool->strings.ga_len)
    {
	if (ga_grow(&pool->strings, 1) == FAIL)
	    return -1;
	pool->strings.ga_len++;
	pool->next_free++;
    }
    else
    {
	str_slot_T *slots = pool->strings.ga_data;

	pool->next_free = slots[idx].next_free;
    }

    {
	str_slot_T *slots = pool->strings.ga_data;
	slots[idx].str = str;
	slots[idx].refcount = 1;
    }
    return idx;
}

/*
 * Unref the string at "idx"
 */
    static void
str_pool_unref(str_pool_T *pool, int idx)
{
    str_slot_T *slots = pool->strings.ga_data;

    if (slots == NULL || slots[idx].str == NULL)
	// Already unused.
	return;

    if (--slots[idx].refcount <= 0)
    {
	VIM_CLEAR(slots[idx].str);
	slots[idx].next_free = pool->next_free;
	pool->next_free = idx;
    }
}

/*
 * Lookup the string from the pool at "idx". Return NULL if not found.
 */
    static char_u *
str_pool_lookup(str_pool_T *pool, int idx)
{
    str_slot_T *slots = pool->strings.ga_data;

    return slots[idx].str;
}

/*
 * Increment refcount of string at index. Does nothing if not found.
 */
    static void
str_pool_ref(str_pool_T *pool, int idx)
{
    str_slot_T *slots = pool->strings.ga_data;

    if (slots[idx].str == NULL)
	return;
    slots[idx].refcount++;
}

    static void
clear_cells(screen_T *scr, scell_T *cells, int rows, int cols)
{
    for (int r = 0; r < rows; r++)
	for (int c = 0; c < cols; c++)
	    scell_clear(GET_CELL(cells, cols, r, c), scr);
}

/*
 * Create a new screen with the intial size. Returns NULL on failure.
 */
    screen_T *
screen_create(int rows, int cols)
{
    screen_T *scr = ALLOC_CLEAR_ONE(screen_T);

    if (scr == NULL)
	return NULL;

    if (screen_resize(scr, rows, cols) == FAIL)
    {
	vim_free(scr);
	return NULL;
    }
    scr->need_redraw = true;
    str_pool_init(&scr->pool);

    return scr;
}

    void
screen_free(screen_T *scr)
{
    sgrid_T *grid = scr->grids;

    while (grid != NULL)
    {
	sgrid_T *next = grid->next;

	sgrid_free(grid);
	grid = next;
    }

    clear_cells(scr, scr->cells, scr->rows, scr->cols);
    str_pool_clear(&scr->pool);
    vim_free(scr->cells);
    vim_free(scr);
}

/*
 * Resize "scr" to "rows" x "cols". Return OK on success and FAIL on failure.
 */
    int
screen_resize(screen_T *scr, int rows, int cols)
{
    size_t sz = (size_t)rows * cols * sizeof(scell_T);
    scell_T *new;

    if (rows == 0 || cols == 0)
	return FAIL;
    if (rows == scr->rows && cols == scr->cols)
	return OK;

    // Must clear all cells first, so that any interned strings are
    // unreferenced.
    clear_cells(scr, scr->cells, scr->rows, scr->cols);

    new = vim_realloc(scr->cells, sz);
    if (new == NULL)
	return FAIL;

    scr->cells = new;
    scr->rows = rows;
    scr->cols = cols;

    return OK;
}

/*
 * Redraw the screen if it is needed. Returns OK on success and FAIL on failure.
 */
    int
screen_redraw(screen_T *scr)
{
    sgrid_T *grid = scr->grids;

    while (grid != NULL)
    {
	if (sgrid_composite(grid) == FAIL)
	    return FAIL;
	grid = grid->next;
    }

    for (int r = 0; r < scr->rows; r++)
	for (int c = 0; c < scr->cols; c++)
	{
	    scell_T *cell = GET_CELL(scr->cells, scr->cols, r, c);
	    char_u  *s;
	    int	    len;

	    if (cell->cont)
		continue;

	    if (cell->interned)
	    {
		s = str_pool_lookup(&scr->pool, cell->c.intern_idx);
		if (unlikely(s == NULL))
		    continue;
		len = cell->len;
	    }
	    else if (cell->len == 0)
	    {
		s = (char_u *)" ";
		len = 1;
	    }
	    else
	    {
		s = (char_u *)cell->c.bytes;
		len = cell->len;
	    }

	    screen_puts_len(s, len, r, c, cell->attr);
	}

    return OK;
}

/*
 * Link "grid" to "list", making sure the list is ordered from lowest zindex to
 * highest.
 */
    static void
link_sgrid(sgrid_T *grid, sgrid_T **list)
{
    sgrid_T *p = *list;
    sgrid_T *prev = NULL;

    while (p != NULL)
    {
	if (grid->zindex < p->zindex)
	    break;
	prev = p;
	p = p->next;
    }

    grid->next = p;
    grid->prev = prev;

    if (p != NULL)
	p->prev = grid;

    if (prev != NULL)
	prev->next = grid;
    else
	*list = grid;
}

    static void
unlink_sgrid(sgrid_T *grid, sgrid_T **list)
{
    if (grid->prev != NULL)
	grid->prev->next = grid->next;
    if (grid->next != NULL)
	grid->next->prev = grid->prev;
    if (*list == grid)
	*list = grid->next;
    grid->prev = grid->next = NULL;
}

/*
 * Create a new screen grid with the given position and dimensions.. Returns
 * NULL on failure.
 */
    static sgrid_T *
sgrid_create_int(screen_T *scr, int row, int col, int rows, int cols)
{
    sgrid_T *grid = ALLOC_CLEAR_ONE(sgrid_T);

    if (grid == NULL)
	return NULL;

    grid->scr = scr;
    grid->row = row;
    grid->col = col;

    if (sgrid_resize(grid, rows, cols) == FAIL)
    {
	vim_free(grid);
	return NULL;
    }
    sgrid_set_position(grid, row, col);

    return grid;
}

    static bool
sgrid_pos_is_valid(sgrid_T *grid, int row, int col)
{
    if (row < 0 || row >= grid->rows)
	return false;
    if (col < 0 || col >= grid->cols)
	return false;
    return true;
}

    sgrid_T *
sgrid_create(screen_T *scr, int row, int col, int rows, int cols)
{
    sgrid_T *grid = sgrid_create_int(scr, row, col, rows, cols);

    if (grid == NULL)
	return NULL;

    link_sgrid(grid, &scr->grids);
    return grid;
}

    void
sgrid_free(sgrid_T *grid)
{
    sgrid_T *child = grid->child;

    while (child != NULL)
    {
	sgrid_T *next = child->next;

	sgrid_free(child);
	child = next;
    }

    clear_cells(grid->scr, grid->cells, grid->rows, grid->cols);
    vim_free(grid->cells);
    unlink_sgrid(grid, &grid->scr->grids);

    vim_free(grid);
}

/*
 * Resize the grid to the new size. Note that this will clear the grid. Return
 * OK on success and FAIL on failure.
 */
    int
sgrid_resize(sgrid_T *grid, int rows, int cols)
{
    size_t sz = rows * cols * sizeof(scell_T);
    scell_T *new;

    if (rows == 0 || cols == 0)
	return FAIL;
    if (rows == grid->rows && cols == grid->cols)
	return OK;

    clear_cells(grid->scr, grid->cells, grid->rows, grid->cols);

    new = vim_realloc(grid->cells, sz);

    if (new == NULL)
	return FAIL;

    grid->cells = new;
    grid->rows = rows;
    grid->cols = cols;
    return OK;
}

    void
sgrid_set_position(sgrid_T *grid, int row, int col)
{
    grid->row = row;
    grid->col = col;
    grid->scr->need_redraw = true;
}

    void
sgrid_get_position(sgrid_T *grid, int *row, int *col)
{
    *row = grid->row;
    *col = grid->col;
}


/*
 * Put a single character (including composing characters) with the given
 * attributes. Returns OK on success and FAIL on failure. If MAYBE is returned,
 * it is out of bounds.
 */
    static int
sgrid_putc_int(sgrid_T *grid, int row, int col, char_u *s, int len, int attr)
{
    int cw;
    scell_T *cell;

    if (len == 0)
	return OK;

    if (!sgrid_pos_is_valid(grid, row, col))
	return MAYBE;

    cell = GET_CELL(grid->cells, grid->cols, row, col);

    // Check if pos is actually inside a double width character. If so, then
    // shift to the right.
    if (cell->cont)
    {
	col++;
	if (!sgrid_pos_is_valid(grid, row, col))
	    return MAYBE;
	cell = GET_CELL(grid->cells, grid->cols, row, col);
    }

    cw = mb_ptr2cells_len(s, len);
    // Check if double width character does not go off the grid, if so then use
    // a dummy character.
    if (col + cw > grid->cols)
    {
	static char c = '>';
	s = (char_u *)&c;
	len = 1;
    }

    scell_clear(cell, grid->scr);

    cell->interned = 0;
    cell->len = 0;

    if ((size_t)len > sizeof(cell->c.bytes))
    {
	// Must intern the string to the pool
	int	idx;
	char_u	*dup = vim_strnsave(s, len);

	if (dup == NULL)
	    return FAIL;

	idx = str_pool_insert(&grid->scr->pool, dup);

	if (idx == -1)
	{
	    vim_free(dup);
	    return FAIL;
	}

	cell->c.intern_idx = idx;
	cell->interned = 1;
	goto exit;
    }

    memcpy(cell->c.bytes, s, len);

exit:
    cell->len = len;

    // If more than one cell is covered, clear and mark the other cells.
    if (cw > 1)
	for (int i = 1; i < cw; i++)
	    if (sgrid_pos_is_valid(grid, col + i, row))
	    {
		scell_T *c = GET_CELL(grid->cells, grid->cols, row, col);

		scell_clear(c, grid->scr);
		c->cont = 1;
	    }

    cell->attr = attr;
    return OK;
}

/*
 * Print a string at the given position. If it goes off the screen, it is
 * clipped. Returns OK on success and FAIL on failure.
 */
    int
sgrid_puts_len(sgrid_T *grid, int x, int y, char_u *s, int len, int attr)
{
    char_u  *p = s;
    int	    idx = 0;

    while ((size_t)(p - s) < (size_t)len)
    {
	int clen = mb_ptr2len_len(p, len - (p - s));
	int res;

	res = sgrid_putc_int(grid, x + idx, y, p, clen, attr);

	if (res == FAIL)
	    return FAIL;
	if (res == MAYBE)
	    break;

	idx += mb_ptr2cells_len(p, len);
	p += clen;
    }
    return OK;
}

    int
sgrid_puts(sgrid_T *grid, int x, int y, char_u *s, int attr)
{
    return sgrid_puts_len(grid, x, y, s, STRLEN(s), attr);
}

    static void
sgrid_get_absolute_position(sgrid_T *grid, int *row, int *col)
{
    int row_off = 0, col_off = 0;

    if (grid->parent != NULL)
	sgrid_get_absolute_position(grid->parent, &row_off, &col_off);

    *row = grid->row + row_off;
    *col = grid->col + col_off;
}

/*
 * Composite the grid cells onto the screen. Returns OK on success and FAIL on
 * failure.
 */
    static int
sgrid_composite(sgrid_T *grid)
{
    screen_T	*scr = grid->scr;
    sgrid_T	*child = grid->child;

    for (int r = 0; r < grid->rows && r < grid->rows; r++)
	for (int c = 0; c < grid->cols && c < scr->cols; c++)
	{
	    int	    arow, acol; // Absolute position
	    scell_T *scr_cell;
	    scell_T *cell = GET_CELL(grid->cells, grid->cols, r, c);

	    sgrid_get_absolute_position(grid, &arow, &acol); 
	    scr_cell = GET_CELL(scr->cells, scr->cols, arow + r, acol + c);

	    // If cell is same, do nothing
	    if (scell_equal(cell, scr_cell, scr))
		continue;

	    scell_clear(scr_cell, scr);

	    if (cell->cont)
	    {
		scr_cell->cont = 1;
	    }
	    if (cell->interned)
	    {
		scr_cell->interned = 1;
		scr_cell->c.intern_idx = cell->c.intern_idx;
		str_pool_ref(&scr->pool, cell->c.intern_idx);
	    }
	    else
	    {
		memcpy(scr_cell->c.bytes, cell->c.bytes, cell->len);
		scr_cell->len = cell->len;
	    }
	}

    // Composite children last (they are on top)
    while (child != NULL)
    {
	if (sgrid_composite(child) == FAIL)
	    return FAIL;
	child = child->next;
    }

    return OK;
}

/*
 * Clear the cell.
 */
    static void
scell_clear(scell_T *cell, screen_T *scr)
{
    if (cell->interned)
	str_pool_unref(&scr->pool, cell->c.intern_idx);
    memset(cell, 0, sizeof(*cell));
}

    static bool
scell_equal(scell_T *cell, scell_T *cmp, screen_T *scr)
{
    if (cell->interned != cmp->interned)
	return false;
    if (cell->cont != cmp->cont)
	return false;
    if (cell->len != cmp->len)
	return false;

    if (cell->interned)
    {
	// Cannot compare indexes, since we don't deduplicate strings
	char_u *s1 = str_pool_lookup(&scr->pool, cell->c.intern_idx);
	char_u *s2 = str_pool_lookup(&scr->pool, cmp->c.intern_idx);

	if (STRCMP(s1, s2) != 0)
	    return false;
    }
    else if (memcmp(cell->c.bytes, cmp->c.bytes, cell->len) != 0)
	return false;

    return true;
}
