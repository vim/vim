/* vi:set ts=8 sts=4 sw=4 noet:
 *
 * VIM - Vi IMproved	by Bram Moolenaar
 *
 * Do ":help uganda"  in Vim to read copying and usage conditions.
 * Do ":help credits" in Vim to see a list of people who contributed.
 * See README.txt for an overview of the Vim source code.
 */

#include "vim.h"

typedef struct
{
    int x, y, w, h;
} srect_T;

typedef struct
{
    // Must hold at least an int, because this buffer is also used to store
    // interned string index. NUL terminated if it is bytes.
    char_u bytes[MAX(4, sizeof(int))];
    sattr_T attr;
    unsigned len : 3; // Length of "bytes". Zero if cleared
    unsigned interned : 1; // Use interned string in pool, used for chars with
			   // composing characters.
    unsigned hidden : 1; // If cell is covered by another cell ontop
    unsigned valid : 1; // If cell does not need to be redrawn
    unsigned db : 1; // If this cell is part of a double width character
} scell_T;

struct sgrid_S
{
    screen_T *scr;
    srect_T pos; // This is relative to "parent" (or screen if "parent" is NULL).

    scell_T *cells; // pos.w * pos.h cells large
    int zindex; // Relative to parent
    int opacity; // Between 0-99, blended to grid underneath
    bool visible;
    bool rl; // If grid should be rendered right to left

    // Full extent of all cells that are dirty. Should never be out of bounds!
    srect_T dirty_ext;

    sgrid_T *parent; // May be NULL
    sgrid_T *children;
    sgrid_T *next;
    sgrid_T *prev;
};

typedef struct
{
    char_u *str;
    int next_free;
} str_slot_T;

typedef struct
{
    garray_T strings;
    int next_free;
} str_pool_T;

struct screen_S
{
    // Last known cursor position
    int cursor_row, cursor_col;

    // 
    int cursor_x, cursor_y;

    // Note that toplevel is a container, it does not contain any cells.
    sgrid_T *toplevel;
    str_pool_T pool;
    bool dirty; // If any grids need to be redrawn
};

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
    }
    return idx;
}

/*
 * Free the string at "idx" and mark the slot unused
 */
    static void
str_pool_remove(str_pool_T *pool, int idx)
{
    str_slot_T *slots = pool->strings.ga_data;

    if (slots == NULL || slots[idx].str == NULL)
	// Already unused.
	return;

    VIM_CLEAR(slots[idx].str);
    slots[idx].next_free = pool->next_free;
    pool->next_free = idx;
}

/*
 * Lookup the string from the pool at "idx". Return NULL if not found.
 */
    static char_u *
str_pool_lookup(str_pool_T *pool, int idx)
{
    str_slot_T *slots = pool->strings.ga_data;

    if (idx >= pool->strings.ga_len)
	return NULL;

    return slots[idx].str;
}

static sgrid_T *sgrid_new_int(screen_T *scr, sgrid_T *parent,
	int x, int y, int w, int h, bool empty);

    static bool
sgrid_pos_is_valid(sgrid_T *grid, int x, int y)
{
    if (x < 0 || x >= grid->pos.w)
	return false;
    if (y < 0 || y >= grid->pos.h)
	return false;
    return true;
}

/*
 * Union the given rectangle to the dirty extents.
 */
    static void
sgrid_union_dirty_ext(sgrid_T *grid, int x, int y, int w, int h)
{
    // Make sure rectangle does not extend beyond the grid bounds.
    if (x < 0)
    {
	w += x; // Subtracts because "x" is negative
	x = 0;
    }
    if (y < 0)
    {
	h += y;
	y = 0;
    }
    if (w < 0)
	w = 0;
    if (h < 0)
	h = 0;
    if (x + w > grid->pos.w)
	w = grid->pos.w - x;
    if (y + h > grid->pos.h)
	h = grid->pos.h - y;

    if (grid->dirty_ext.w == 0 && grid->dirty_ext.h == 0)
    {
	grid->dirty_ext.x = x;
	grid->dirty_ext.y = y;
	grid->dirty_ext.w = w;
	grid->dirty_ext.h = h;
    }
    else
    {
	int x2 = grid->dirty_ext.x + grid->dirty_ext.w;
	int y2 = grid->dirty_ext.y + grid->dirty_ext.h;

	if (x < grid->dirty_ext.x)
	    grid->dirty_ext.x = x;
	if (y < grid->dirty_ext.y)
	    grid->dirty_ext.y = y;
	if (x + w > x2)
	    x2 = x + w;
	if (y + h > y2)
	    y2 = y + h;

	grid->dirty_ext.w = x2 - grid->dirty_ext.x;
	grid->dirty_ext.h = y2 - grid->dirty_ext.y;
    }
}

/*
 * Update the dirty extents of the grid and redraw screen later. If "w" and "h"
 * are both zero, then the grid dimensions are used.
 */
    static void
sgrid_set_dirty(sgrid_T *grid, int x, int y, int w, int h)
{
    if (w == 0 && h == 0)
    {
	w = grid->pos.w;
	h = grid->pos.h;
    }
    sgrid_union_dirty_ext(grid, x, y, w, h);
    grid->scr->dirty = true;
}

    screen_T *
screen_new(int w, int h)
{
    screen_T *scr = ALLOC_CLEAR_ONE(screen_T);

    if (scr == NULL)
	return NULL;

    // Must do this before because "pool" will be used.
    str_pool_init(&scr->pool);

    scr->toplevel = sgrid_new_int(scr, NULL, 0, 0, w, h, true);
    if (scr->toplevel == NULL)
    {
	vim_free(scr);
	return NULL;
    }
    sgrid_set_dirty(scr->toplevel, 0, 0, 0, 0);
    sgrid_set_visible(scr->toplevel, true);

    return scr;
}

    void
screen_free(screen_T *scr)
{
    str_pool_clear(&scr->pool); // Must call before to prevent leak
    sgrid_free(scr->toplevel);
    vim_free(scr);
}

    static bool
scell_interned(scell_T *cell)
{
    return cell->interned;
}

    static int
scell_interned_idx(scell_T *cell)
{
    int idx;

    memcpy(&idx, cell->bytes, sizeof(idx));
    return idx;
}

/*
 * Clear the cell
 */
    static void
scell_clear(scell_T *cell, screen_T *screen)
{
    // If cell refers to an interned string, remove the string from the pool
    if (scell_interned(cell))
	str_pool_remove(&screen->pool, scell_interned_idx(cell));

    cell->len = 0;
    cell->interned = 0;
    cell->hidden = 0;
    cell->valid = 0;
    cell->db = 0;

}

    static scell_T *
sgrid_cell(sgrid_T *grid, int x, int y)
{
    return grid->cells + y * grid->pos.w + x;
}

    static void
sgrid_clear(sgrid_T *grid)
{
    for (int y = 0; y < grid->pos.h; y++)
	for (int x = 0; x < grid->pos.w; x++)
	    scell_clear(sgrid_cell(grid, x, y), grid->scr);
}


/*
 * Resize the grid to the new size and clear it. Returns OK on success and FAIL on failure.
 * Note that on failure, screen will be in an undefined state.
 */
    int
sgrid_resize(sgrid_T *grid, int w, int h)
{
    sgrid_T *child = grid->children;
    scell_T *new;

    if (grid->scr->toplevel == grid)
	goto children;

    if (w == grid->pos.w && h == grid->pos.h)
	return OK;

    // Clear all cells, unless grid has a zero size, do it after.
    sgrid_clear(grid);

    new = vim_realloc(grid->cells, (size_t)w * (size_t)h * sizeof(scell_T));
    if (new == NULL)
    {
	if (w == 0 || h == 0)
	{
	    grid->cells = NULL;
	    grid->pos.w = w;
	    grid->pos.h = h;
	    grid->dirty_ext.x = grid->dirty_ext.y = 0;
	    grid->dirty_ext.w = grid->dirty_ext.h = 0;
	    goto children;
	}
	return FAIL;
    }

    grid->cells = new;
    grid->pos.w = w;
    grid->pos.h = h;
    vim_memset(new, 0, (size_t)w * h * sizeof(scell_T));

    // Clip the dirty region if needed
    if (grid->dirty_ext.x >= w || grid->dirty_ext.y >= h)
    {
	grid->dirty_ext.w = 0;
	grid->dirty_ext.h = 0;
    }
    else
    {
	if (grid->dirty_ext.x + grid->dirty_ext.w > w)
	    grid->dirty_ext.w = w - grid->dirty_ext.x;
	if (grid->dirty_ext.y + grid->dirty_ext.h > h)
	    grid->dirty_ext.h = h - grid->dirty_ext.y;
    }

children:
    // Resize children that would be clipped
    while (child != NULL)
    {
	int cw = child->pos.w, ch = child->pos.h;

	if (child->pos.x + child->pos.w > w)
	    cw = w - child->pos.x;
	if (child->pos.y + child->pos.h > h)
	    ch = h - child->pos.y;

	if (cw != child->pos.w || ch != child->pos.h)
	    if (sgrid_resize(child, cw, ch) == FAIL)
		return FAIL;
	child = child->next;
    }

    return OK;
}

/*
 * Resize the screen, this will also clear it and all grids. Returns OK on
 * success and FAIl on failure.
 */
    int
screen_resize(screen_T *scr, int w, int h)
{
    return sgrid_resize(scr->toplevel, w, h);
}

/*
 * Link "grid" to the children of parent "l", making sure the list is ordered from highest
 * zindex to lowest.
 */
    static void
sgrid_link(sgrid_T *grid, sgrid_T *parent)
{
    sgrid_T *p = parent->children;
    sgrid_T *prev = NULL;

    while (p != NULL)
    {
	if (grid->zindex > p->zindex)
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
	parent->children = grid;
}

    static void
sgrid_unlink(sgrid_T *grid)
{
    if (grid->prev != NULL)
	grid->prev->next = grid->next;
    if (grid->next != NULL)
	grid->next->prev = grid->prev;
    if (grid->parent != NULL && grid->parent->children == grid)
	grid->parent->children = grid->next;
    grid->prev = grid->next = NULL;
}

/*
 * Allocate a new grid with the given parent (which may be NULL to use
 * toplevel). It will have a zindex of zero by default. Note that it is not
 * visible by default. Returns NULL on failure. If "empty" is true, the grid
 * won't contain any cells.
 */
    static sgrid_T *
sgrid_new_int(screen_T *scr, sgrid_T *parent, int x, int y, int w, int h, bool empty)
{
    sgrid_T *grid = ALLOC_CLEAR_ONE(sgrid_T);

    if (grid == NULL)
	return NULL;

    grid->scr = scr;

    if (w > 0 && h > 0 && sgrid_resize(grid, w, h) == FAIL)
    {
	vim_free(grid);
	return NULL;
    }

    grid->pos.x = x;
    grid->pos.y = y;

    if (parent == NULL)
	parent = scr->toplevel;

    if (parent != NULL)
    {
	grid->parent = parent;

	sgrid_link(grid, parent);
    }

    return grid;
}

    sgrid_T *
sgrid_new(screen_T *scr, sgrid_T *parent, int x, int y, int w, int h)
{
    return sgrid_new_int(scr, parent, x, y, w, h, false);
}

    void
sgrid_free(sgrid_T *grid)
{
    sgrid_T *child = grid->children;
    while (child != NULL)
    {
	sgrid_T *next = child->next;

	sgrid_free(child);
	child = next;
    }

    sgrid_unlink(grid);
    vim_free(grid->cells);
    vim_free(grid);
}

    void
sgrid_set_visible(sgrid_T *grid, bool visible)
{
    grid->visible = visible;
    sgrid_set_dirty(grid, 0, 0, 0, 0);
}

/*
 * Put a single character/glyph at (x, y) with the given attributes. Returns OK
 * on success and FAIL on failure. If MAYBE is returned, it is out of bounds.
 */
    static int
sgrid_putc_int(sgrid_T *grid, int x, int y, char_u *s, int len, int attr)
{
    scell_T *cell;

    if (len == 0)
	return OK;

    if (!sgrid_pos_is_valid(grid, x, y))
	return MAYBE;

    cell = sgrid_cell(grid, x, y);

    // Check if pos is actually inside a double width character. If so, then
    // shift to the right.
    if (cell->db)
    {
	x++;
	if (!sgrid_pos_is_valid(grid, x, y))
	    return MAYBE;
	cell = sgrid_cell(grid, x, y);
    }

    scell_clear(cell, grid->scr);

    cell->hidden = 0;
    cell->valid = 0;

    // Excluding extra 1 byte for NUL
    if (len >= sizeof(cell->bytes))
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

	cell->interned = 1;
	cell->len = 0;
	memcpy(cell->bytes, &idx, sizeof(idx));
	goto exit;
    }

    cell->len = len;
    memcpy(cell->bytes, s, len);
    // Must NUL terminate
    cell->bytes[len] = NUL;

exit:
    {
	// If more than one cell is covered, mark the other cells as cleared
	int cw = mb_ptr2cells_len(s, len);

	if (cw > 1)
	    for (int i = 1; i < cw; i++)
		if (sgrid_pos_is_valid(grid, x + i, y))
		{
		    scell_T *c = sgrid_cell(grid, x + i, y);
		    scell_clear(c, grid->scr);
		    c->db = 1;
		}

	// Update dirty extents
	sgrid_set_dirty(grid, x, y, cw, 1);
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

    while ((p - s) < (size_t)len)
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

    void
sgrid_set_position(sgrid_T *grid, int x, int y)
{
    sgrid_T *parent = grid->parent;

    // Dirty old region and the new region
    sgrid_set_dirty(parent, grid->pos.x, grid->pos.y, 0, 0);
    sgrid_set_dirty(grid, 0, 0, 0, 0);

    grid->pos.x = x;
    grid->pos.y = y;
}

    void
sgrid_get_position(sgrid_T *grid, int *x, int *y)
{
    *x = grid->pos.x;
    *y = grid->pos.y;
}

/*
 * Hide the cell of "parent" at (x,  y).
 */
    static void
sgrid_hide_cell(sgrid_T *parent, int x, int y)
{
    scell_T *cell = sgrid_cell(parent, x, y);

    cell->hidden = 1;
    if (parent->parent != NULL)
	// Hide parent cell
	sgrid_hide_cell(parent->parent,
		x + parent->pos.x, y + parent->pos.y);
}

    static void
sgrid_absolute_pos(sgrid_T *grid, int *x, int *y)
{
    int x_off = 0, y_off = 0;

    if (grid->parent != NULL)
	sgrid_absolute_pos(grid->parent, &x_off, &y_off);

    *x = grid->pos.x + x_off;
    *y = grid->pos.y + y_off;
}

/*
 * Draw "grid", which should be toplevel, to the screen. Returns OK on success and FAIL on failure.
 */
    static int
sgrid_redraw(sgrid_T *grid)
{
    screen_T	*scr = grid->scr;
    sgrid_T	*parent = grid->parent;
    sgrid_T	*child = grid->children;
    int		x_off = 0, y_off = 0;
    int		ax, ay;

    sgrid_absolute_pos(grid, &ax, &ay);

    // Must reset all "hidden" flags for every cell. Do this before redrawing
    // children.
    if (grid->visible && grid->cells != NULL)
	for (int y = grid->dirty_ext.y;
		y < grid->dirty_ext.y + grid->dirty_ext.h; y++)
	    for (int x = grid->dirty_ext.x;
		    x < grid->dirty_ext.x + grid->dirty_ext.w; x++)
		sgrid_cell(grid, x, y)->hidden = 0;

    // Draw children first
    while (child != NULL)
    {
	if (sgrid_redraw(child) == FAIL)
	    return FAIL;
	child = child->next;
    }

    if (!grid->visible || grid->cells == NULL)
	return OK;

    if (parent != NULL)
    {
	x_off = grid->pos.x;
	y_off = grid->pos.y;
    }

    drawing_grid = true;

    // TODO: handle 'rightleft'
    for (int y = grid->dirty_ext.y; y < grid->dirty_ext.y + grid->dirty_ext.h; y++)
	for (int x = grid->dirty_ext.x; x < grid->dirty_ext.x + grid->dirty_ext.w; x++)
	{
	    scell_T *cell = sgrid_cell(grid, x, y);
	    char_u  *str = NULL;
	    int	    px = x + x_off, py = y + y_off;

	    if (cell->hidden || (cell->len == 0 && !cell->interned))
		continue;

	    if (parent != NULL && parent->cells != NULL)
	    {
		// If parent cell is also hidden, then it applies to this cell as
		// well. If cell is out of the parent bounds, then do nothing.
		if (!sgrid_pos_is_valid(parent, px, py) || sgrid_cell(parent, px, py)->hidden)
		    continue;

		sgrid_hide_cell(parent, px, py);
	    }

	    if (cell->valid)
		continue;

	    // If first byte is 0xFF (invalid unicode), then use the string pool to
	    // find the string to output.
	    if (scell_interned(cell))
	    {
		char_u *istr = str_pool_lookup(&scr->pool, scell_interned_idx(cell));

		// Shouldn't be NULL...
		if (likely(istr != NULL))
		    str = istr;
		else
		    siemsg("Could not find interned string for cell");
	    }
	    else
		str = cell->bytes;

	    if (str != NULL)
	    {
		screen_puts(str, ay + y, ax + x, cell->attr);
		cell->valid = 1;
	    }
	}

    drawing_grid = false;

    grid->dirty_ext.x = grid->dirty_ext.y = 0;
    grid->dirty_ext.w = grid->dirty_ext.h = 0;
    out_flush();

    return OK;
}

    int
screen_redraw(screen_T *scr)
{
    if (!scr->dirty)
	return OK;
    scr->dirty = false;
    return sgrid_redraw(scr->toplevel);
}
