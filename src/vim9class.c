/* vi:set ts=8 sts=4 sw=4 noet:
 *
 * VIM - Vi IMproved	by Bram Moolenaar
 *
 * Do ":help uganda"  in Vim to read copying and usage conditions.
 * Do ":help credits" in Vim to see a list of people who contributed.
 * See README.txt for an overview of the Vim source code.
 */

/*
 * vim9class.c: Vim9 script class support
 */

#define USING_FLOAT_STUFF
#include "vim.h"

#if defined(FEAT_EVAL)

static void class_free(class_T *cl);
static int class_get_selfrefs(class_T *cl);
static void generic_class_init(class_T *cl, generic_args_tab_T *gatab);
static void generic_class_remove_parents(class_T *cl, class_T *parent,
					      class_T **intfs, int intf_count);
static int generic_class_in_use(class_T *cl);
static void generic_class_clear_items(class_T *cl);
static void set_class_extended(class_T *cl);
static class_T *generic_class_get_with_types(class_T *cl, type_T **args,
								int argcount);

static class_T *first_class = NULL;
static class_T *next_nonref_class = NULL;

/*
 * Call this function when a class has been created.  It will be added to the
 * list headed by "first_class".
 */
    static void
class_created(class_T *cl)
{
    if (first_class != NULL)
    {
	cl->class_next_used = first_class;
	first_class->class_prev_used = cl;
    }
    first_class = cl;
}

/*
 * Call this function when a class has been cleared and is about to be freed.
 * It is removed from the list headed by "first_class".
 */
    static void
class_cleared(class_T *cl)
{
    if (cl->class_next_used != NULL)
	cl->class_next_used->class_prev_used = cl->class_prev_used;
    if (cl->class_prev_used != NULL)
	cl->class_prev_used->class_next_used = cl->class_next_used;
    else if (first_class == cl)
	first_class = cl->class_next_used;

    // update the next class to check if needed
    if (cl == next_nonref_class)
	next_nonref_class = cl->class_next_used;
}

/*
 * Parse a member declaration, both object and class member.
 * Returns OK or FAIL.  When OK then "varname_end" is set to just after the
 * variable name and "type_ret" is set to the declared or detected type.
 * "init_expr" is set to the initialisation expression (allocated), if there is
 * one.  For an interface "init_expr" is NULL.
 */
    static int
parse_member(
    exarg_T	*eap,
    char_u	*line,
    char_u	*varname,
    int		has_public,	    // TRUE if "public" seen before "varname"
    char_u	**varname_end,
    int		*has_type,
    garray_T	*type_list,
    type_T	**type_ret,
    char_u	**init_expr)
{
    *varname_end = to_name_end(varname, FALSE);
    if (*varname == '_' && has_public)
    {
	semsg(_(e_public_variable_name_cannot_start_with_underscore_str), line);
	return FAIL;
    }

    char_u *colon = skipwhite(*varname_end);
    char_u *type_arg = colon;
    type_T *type = NULL;
    *has_type = FALSE;
    if (*colon == ':')
    {
	if (VIM_ISWHITE(**varname_end))
	{
	    semsg(_(e_no_white_space_allowed_before_colon_str), varname);
	    return FAIL;
	}
	if (!VIM_ISWHITE(colon[1]))
	{
	    semsg(_(e_white_space_required_after_str_str), ":", varname);
	    return FAIL;
	}
	type_arg = skipwhite(colon + 1);
	type = parse_type(&type_arg, type_list, NULL, TRUE);
	if (type == NULL || !valid_declaration_type(type))
	    return FAIL;
	*has_type = TRUE;
    }

    char_u *init_arg = skipwhite(type_arg);
    if (type == NULL && *init_arg != '=')
    {
	emsg(_(e_type_or_initialization_required));
	return FAIL;
    }

    if (init_expr == NULL && *init_arg == '=')
    {
	emsg(_(e_cannot_initialize_variable_in_interface));
	return FAIL;
    }

    if (*init_arg == '=')
    {
	evalarg_T evalarg;
	char_u *expr_start, *expr_end;

	if (!VIM_ISWHITE(init_arg[-1]) || !VIM_ISWHITE(init_arg[1]))
	{
	    semsg(_(e_white_space_required_before_and_after_str_at_str),
							"=", type_arg);
	    return FAIL;
	}
	init_arg = skipwhite(init_arg + 1);

	fill_evalarg_from_eap(&evalarg, eap, FALSE);
	if (skip_expr_concatenate(&init_arg, &expr_start, &expr_end,
							    &evalarg) == FAIL)
	{
	    clear_evalarg(&evalarg, NULL);
	    return FAIL;
	}

	init_arg = skipwhite(init_arg);
	if (*init_arg != NUL && !vim9_comment_start(init_arg))
	{
	    semsg(_(e_trailing_characters_str), init_arg);
	    clear_evalarg(&evalarg, NULL);
	    return FAIL;
	}

	// No type specified for the member.  Set it to "any" and the correct
	// type will be set when the object is instantiated.
	if (type == NULL)
	    type = &t_any;

	*init_expr = vim_strnsave(expr_start, expr_end - expr_start);
	// Free the memory pointed by expr_start.
	clear_evalarg(&evalarg, NULL);
    }
    else if (!valid_declaration_type(type))
	return FAIL;

    *type_ret = type;
    return OK;
}

/*
 * Add a member to an object or a class.
 * Returns OK when successful, "init_expr" will be consumed then.
 * Returns OK on success and FAIL on memory allocation failure (caller might
 * need to free "init_expr").
 */
    static int
add_member(
    garray_T	*gap,
    char_u	*varname,
    char_u	*varname_end,
    int		has_public,
    int		has_final,
    int		has_const,
    int		has_type,
    type_T	*type,
    char_u	*init_expr)
{
    if (ga_grow(gap, 1) == FAIL)
	return FAIL;
    ocmember_T *m = ((ocmember_T *)gap->ga_data) + gap->ga_len;
    m->ocm_name.length = (size_t)(varname_end - varname);
    m->ocm_name.string = vim_strnsave(varname, m->ocm_name.length);
    if (m->ocm_name.string == NULL)
    {
	m->ocm_name.length = 0;
	return FAIL;
    }
    m->ocm_access = has_public ? VIM_ACCESS_ALL
		      : *varname == '_' ? VIM_ACCESS_PRIVATE : VIM_ACCESS_READ;
    if (has_final)
	m->ocm_flags |= OCMFLAG_FINAL;
    if (has_const)
	m->ocm_flags |= OCMFLAG_CONST;
    if (has_type)
	m->ocm_flags |= OCMFLAG_HAS_TYPE;
    m->ocm_type = type;
    if (init_expr != NULL)
    {
	m->ocm_init = init_expr;
	// Save the script context, we need it when evaluating or compiling the
	// initializer expression.
	m->ocm_init_sctx = current_sctx;
	m->ocm_init_sctx.sc_lnum += SOURCING_LNUM;
    }
    ++gap->ga_len;
    return OK;
}

/*
 * Move the class or object members found while parsing a class into the class.
 * "gap" contains the found members.
 * "parent_members" points to the members in the parent class (if any)
 * "parent_count" is the number of members in the parent class
 * "members" will be set to the newly allocated array of members and
 * "member_count" set to the number of members.
 * Returns OK on success and FAIL on memory allocation failure.
 */
    static int
add_members_to_class(
    garray_T	*gap,
    ocmember_T	*parent_members,
    int		parent_count,
    ocmember_T	**members,
    int		*member_count)
{
    *member_count = parent_count + gap->ga_len;
    *members = *member_count == 0 ? NULL
				       : ALLOC_MULT(ocmember_T, *member_count);
    if (*member_count > 0 && *members == NULL)
    {
	*member_count = 0;
	return FAIL;
    }
    for (int i = 0; i < parent_count; ++i)
    {
	// parent members need to be copied
	ocmember_T	*m = *members + i;
	*m = parent_members[i];
	m->ocm_name.string = vim_strnsave(m->ocm_name.string, m->ocm_name.length);
	if (m->ocm_init != NULL)
	    m->ocm_init = vim_strsave(m->ocm_init);
	if (m->ocm_name.string == NULL
		|| (parent_members[i].ocm_init != NULL && m->ocm_init == NULL))
	{
	    // Only the members copied so far are valid, the class is freed
	    // with them.
	    VIM_CLEAR_STRING(m->ocm_name);
	    VIM_CLEAR(m->ocm_init);
	    *member_count = i;
	    return FAIL;
	}
    }
    if (gap->ga_len > 0)
	// new members are moved
	mch_memmove(*members + parent_count,
			       gap->ga_data, sizeof(ocmember_T) * gap->ga_len);
    VIM_CLEAR(gap->ga_data);
    return OK;
}

/*
 * Convert a member index "idx" of interface "itf" to the member index of class
 * "cl" implementing that interface.
 */
    int
object_index_from_itf_index(class_T *itf, int is_method, int idx, class_T *cl)
{
    if (idx >= (is_method ? itf->class_obj_method_count
				   : itf->class_obj_member_count))
    {
	siemsg("index %d out of range for interface %s", idx, itf->class_name.string);
	return 0;
    }

    // If "cl" is the interface or the class that is extended, then the method
    // index can be used directly and there is no need to search for the method
    // index in one of the child classes.
    if (cl == itf)
	return idx;

    itf2class_T		*i2c = NULL;
    int			searching = TRUE;
    int			method_offset = 0;

    for (class_T *super = cl; super != NULL && searching;
						super = super->class_extends)
    {
	for (i2c = itf->class_itf2class; i2c != NULL; i2c = i2c->i2c_next)
	{
	    if (i2c->i2c_class == super && i2c->i2c_is_method == is_method)
	    {
		searching = FALSE;
		break;
	    }
	}
	if (searching && is_method)
	    // The parent class methods are stored after the current class
	    // methods.
	    method_offset += super->class_obj_method_count_child;
    }
    if (i2c == NULL)
    {
	siemsg("class %s not found on interface %s",
					      cl->class_name.string, itf->class_name.string);
	return 0;
    }

    // A table follows the i2c for the class
    int *table = (int *)(i2c + 1);
    // "method_offset" is 0, if method is in the current class.  If method
    // is in a parent class, then it is non-zero.
    return table[idx] + method_offset;
}

/*
 * Evaluate "name" into "tv" again, after the class was checked without using
 * the type arguments (EVAL_VAR_NO_GENERIC), now getting the class with the
 * type arguments, if any.  "tv" is cleared first.  On failure gives the error
 * "emsg" with "name", unless an error for the type arguments was given.
 * Returns OK or FAIL.
 */
    static int
eval_class_with_type_args(char_u *name, typval_T *tv, char *emsg)
{
    int called_emsg_before = called_emsg;

    clear_tv(tv);
    if (eval_variable_import(name, tv, 0) == OK)
	return OK;
    if (called_emsg == called_emsg_before)
	semsg(_(emsg), name);
    return FAIL;
}

/*
 * Check whether a class named "extends_name" is present.  If the class is
 * valid, then "extends_clp" is set with the class pointer.
 * Returns TRUE if the class name "extends_names" is a valid class.
 */
    static int
validate_extends_class(
    class_T *cl,
    char_u  *extends_name,
    class_T **extends_clp,
    int	    is_class)
{
    typval_T	tv;
    int		success = FALSE;
    size_t	len = cl->class_name.length;

    // A class cannot extend itself, also not with type arguments.
    if (STRNCMP(cl->class_name.string, extends_name, len) == 0
		&& (extends_name[len] == NUL || extends_name[len] == '<'))
    {
	semsg(_(e_cannot_extend_str), extends_name);
	return success;
    }

    // Check the class before creating a concrete class of a generic class
    // with the type arguments: when one of them is a type variable of "cl"
    // (e.g. "I<T>") and the class cannot be used, it would not be removed
    // from the table of the generic class when "cl" is freed.
    tv.v_type = VAR_UNKNOWN;
    if (eval_variable_import(extends_name, &tv, EVAL_VAR_NO_GENERIC) == FAIL)
    {
	semsg(_(e_class_name_not_found_str), extends_name);
	return success;
    }

    if (tv.v_type != VAR_CLASS || tv.vval.v_class == NULL
	    || (is_class && IS_INTERFACE(tv.vval.v_class))
	    || (!is_class && !IS_INTERFACE(tv.vval.v_class))
	    || (is_class && IS_ENUM(tv.vval.v_class)))
    {
	// a class cannot extend an interface
	// an interface cannot extend a class
	// a class cannot extend an enum.
	semsg(_(e_cannot_extend_str), extends_name);
    }
    else
    {
	if (eval_class_with_type_args(extends_name, &tv,
					    e_class_name_not_found_str) == FAIL)
	    return success;

	class_T *extends_cl = tv.vval.v_class;
	++extends_cl->class_refcount;
	*extends_clp = extends_cl;
	success = TRUE;
    }
    clear_tv(&tv);

    return success;
}

/*
 * Check a generic method is extended by a generic method and the number of
 * type variables match.
 */
    static int
validate_extends_generic_method(
    class_T *super_cl,
    ufunc_T *super_fp,
    ufunc_T *cl_fp)
{
    char	*msg = NULL;

    if (cl_fp->uf_generic_argcount == super_fp->uf_generic_argcount)
	return TRUE;

    if (super_fp->uf_generic_argcount == 0)
	msg = e_concrete_method_str_override_with_generic_method_in_class_str;
    else if (cl_fp->uf_generic_argcount == 0)
	msg = e_generic_method_str_override_with_concrete_method_in_class_str;
    else
	msg = e_generic_method_str_type_arguments_mismatch_in_class_str;

    semsg(_(msg), cl_fp->uf_name, super_cl->class_name.string);
    return FALSE;
}

/*
 * Check method names in the parent class lineage to make sure the access is
 * the same for overridden methods.
 */
    static int
validate_extends_methods(
    garray_T	*objmethods_gap,
    class_T	*extends_cl)
{
    class_T	*super = extends_cl;
    int		method_count = objmethods_gap->ga_len;
    ufunc_T	**cl_fp = (ufunc_T **)(objmethods_gap->ga_data);

    while (super != NULL)
    {
	int extends_method_count = super->class_obj_method_count_child;
	if (extends_method_count == 0)
	{
	    super = super->class_extends;
	    continue;
	}

	ufunc_T **extends_methods = super->class_obj_methods;

	for (int i = 0; i < extends_method_count; i++)
	{
	    char_u  *pstr = extends_methods[i]->uf_name;
	    int	    extends_private = (*pstr == '_');
	    if (extends_private)
		pstr++;

	    // When comparing the method names, ignore the access type (public
	    // and private methods are considered the same).
	    for (int j = 0; j < method_count; j++)
	    {
		char_u  *qstr = cl_fp[j]->uf_name;
		int	priv_method = (*qstr == '_');
		if (priv_method)
		    qstr++;
		if (STRCMP(pstr, qstr) == 0)
		{
		    if (priv_method != extends_private)
		    {
			// Method access is different between the super class
			// and the subclass
			semsg(_(e_method_str_of_class_str_has_different_access),
				cl_fp[j]->uf_name, super->class_name.string);
			return FALSE;
		    }

		    if (!validate_extends_generic_method(super,
						extends_methods[i], cl_fp[j]))
			    return FALSE;
		}
	    }
	}
	super = super->class_extends;
    }

    return TRUE;
}

/*
 * Check whether a object member variable in "objmembers_gap" is a duplicate of
 * a member in any of the extended parent class lineage.  Returns TRUE if there
 * are no duplicates.
 */
    static int
extends_check_dup_members(
    garray_T	*objmembers_gap,
    class_T	*extends_cl)
{
    int member_count = objmembers_gap->ga_len;
    if (member_count == 0)
	return TRUE;

    ocmember_T *members = (ocmember_T *)(objmembers_gap->ga_data);

    // Validate each member variable
    for (int c_i = 0; c_i < member_count; c_i++)
    {
	class_T	    *p_cl = extends_cl;
	ocmember_T  *c_m = members + c_i;
	bool	    c_protected = (*c_m->ocm_name.string == '_');
	char_u	    *pstr = c_m->ocm_name.string + c_protected;

	// Check in all the parent classes in the lineage
	while (p_cl != NULL)
	{
	    int p_member_count = p_cl->class_obj_member_count;

	    if (p_member_count == 0)
	    {
		p_cl = p_cl->class_extends;
		continue;
	    }
	    ocmember_T *p_members = p_cl->class_obj_members;

	    // Compare against all the members in the parent class
	    for (int p_i = 0; p_i < p_member_count; p_i++)
	    {
		ocmember_T  *p_m = p_members + p_i;
		bool	    p_protected = (*p_m->ocm_name.string == '_');
		char_u	    *qstr = p_m->ocm_name.string + p_protected;
		if (STRCMP(pstr, qstr) == 0)
		{
		    if (c_protected != p_protected)
			semsg(_(e_public_and_protected_member_have_same_name_str_str),
				pstr, pstr);
		    else
			semsg(_(e_duplicate_variable_str),
				c_m->ocm_name.string);
		    return FALSE;
		}
	    }

	    p_cl = p_cl->class_extends;
	}
    }

    return TRUE;
}

/*
 * Compare the variable type of interface variables in "objmembers_gap" against
 * the variable in any of the extended super interface lineage.  Used to
 * compare the variable types when extending interfaces.  Returns TRUE if the
 * variable types are the same.
 */
    static int
extends_check_intf_var_type(
    garray_T	*objmembers_gap,
    class_T	*extends_cl)
{
    int member_count = objmembers_gap->ga_len;
    if (member_count == 0)
	return TRUE;

    ocmember_T *members = (ocmember_T *)(objmembers_gap->ga_data);

    // Validate each member variable
    for (int c_i = 0; c_i < member_count; c_i++)
    {
	class_T	    *p_cl = extends_cl;
	ocmember_T  *c_m = members + c_i;
	int	    var_found = FALSE;

	// Check in all the parent classes in the lineage
	while (p_cl != NULL && !var_found)
	{
	    int p_member_count = p_cl->class_obj_member_count;
	    if (p_member_count == 0)
	    {
		p_cl = p_cl->class_extends;
		continue;
	    }
	    ocmember_T *p_members = p_cl->class_obj_members;

	    // Compare against all the members in the parent class
	    for (int p_i = 0; p_i < p_member_count; p_i++)
	    {
		where_T		where = WHERE_INIT;
		ocmember_T	*p_m = p_members + p_i;

		if (STRCMP(p_m->ocm_name.string, c_m->ocm_name.string) != 0)
		    continue;

		// Ensure the type is matching.
		where.wt_func_name = (char *)c_m->ocm_name.string;
		where.wt_kind = WT_MEMBER;

		if (check_type(p_m->ocm_type, c_m->ocm_type, TRUE,
								where) == FAIL)
		    return FALSE;

		var_found = TRUE;
	    }

	    p_cl = p_cl->class_extends;
	}
    }

    return TRUE;
}

/*
 * When extending an abstract class, check whether all the abstract methods in
 * the parent class are implemented.  Returns TRUE if all the methods are
 * implemented.
 */
    static int
validate_abstract_class_methods(
    garray_T	*classmethods_gap,
    garray_T	*objmethods_gap,
    class_T	*extends_cl)
{
    for (int loop = 1; loop <= 2; ++loop)
    {
	// loop == 1: check class methods
	// loop == 2: check object methods
	int extends_method_count = loop == 1
				? extends_cl->class_class_function_count
				: extends_cl->class_obj_method_count;
	if (extends_method_count == 0)
	    continue;

	ufunc_T **extends_methods = loop == 1
				? extends_cl->class_class_functions
				: extends_cl->class_obj_methods;

	int method_count = loop == 1 ? classmethods_gap->ga_len
						: objmethods_gap->ga_len;
	ufunc_T **cl_fp = (ufunc_T **)(loop == 1
						? classmethods_gap->ga_data
						: objmethods_gap->ga_data);

	for (int i = 0; i < extends_method_count; i++)
	{
	    ufunc_T *uf = extends_methods[i];
	    if (!IS_ABSTRACT_METHOD(uf))
		continue;

	    int	concrete_method_found = FALSE;
	    int	j = 0;

	    // Check if the abstract method is already implemented in one of
	    // the parent classes.
	    for (j = 0; !concrete_method_found && j < i; j++)
	    {
		ufunc_T *uf2 = extends_methods[j];
		if (!IS_ABSTRACT_METHOD(uf2) &&
			STRCMP(uf->uf_name, uf2->uf_name) == 0)
		    concrete_method_found = TRUE;
	    }

	    if (concrete_method_found)
		continue;

	    for (j = 0; j < method_count; j++)
	    {
		if (STRCMP(uf->uf_name, cl_fp[j]->uf_name) == 0)
		{
		    concrete_method_found = TRUE;
		    break;
		}
	    }

	    if (!concrete_method_found)
	    {
		semsg(_(e_abstract_method_str_not_implemented), uf->uf_name);
		return FALSE;
	    }
	}
    }

    return TRUE;
}

/*
 * Returns TRUE if the interface variable "if_var" is present in the list of
 * variables in "cl_mt" or in the parent lineage of one of the extended classes
 * in "extends_cl".  For a class variable, 'is_class_var' is TRUE.
 */
    static int
intf_variable_present(
    char_u	*intf_class_name,
    ocmember_T *if_var,
    ocmember_T *cl_mt,
    int		cl_member_count,
    class_T	*extends_cl)
{
    int		variable_present  = FALSE;

    for (int cl_i = 0; cl_i < cl_member_count; ++cl_i)
    {
	ocmember_T	*m = &cl_mt[cl_i];
	where_T		where = WHERE_INIT;

	if (STRCMP(if_var->ocm_name.string, m->ocm_name.string) != 0)
	    continue;

	// Ensure the access type is same
	if (if_var->ocm_access != m->ocm_access)
	{
	    semsg(_(e_variable_str_of_interface_str_has_different_access),
		    if_var->ocm_name.string, intf_class_name);
	    return FALSE;
	}

	// Ensure the type is matching.
	if (m->ocm_type == &t_any)
	{
	    // variable type is not specified.  Use the variable type in the
	    // interface.
	    m->ocm_type = if_var->ocm_type;
	}
	else
	{
	    where.wt_func_name = (char *)m->ocm_name.string;
	    where.wt_kind = WT_MEMBER;
	    if (check_type(if_var->ocm_type, m->ocm_type, TRUE,
							    where) == FAIL)
		return FALSE;
	}

	variable_present = TRUE;
	break;
    }

    if (!variable_present && extends_cl != NULL)
    {
	int ext_cl_count = extends_cl->class_obj_member_count;
	ocmember_T *ext_cl_mt = extends_cl->class_obj_members;
	return intf_variable_present(intf_class_name, if_var,
					ext_cl_mt, ext_cl_count,
					extends_cl->class_extends);
    }

    return variable_present;
}

/*
 * Check the variables of the interface class "ifcl" match object variables
 * ("objmembers_gap") of a class.
 * Returns TRUE if the object variables names are valid.
 */
    static int
validate_interface_variables(
    char_u	*intf_class_name,
    class_T	*ifcl,
    garray_T	*objmembers_gap,
    class_T	*extends_cl)
{
    int if_count = ifcl->class_obj_member_count;
    if (if_count == 0)
	return TRUE;

    ocmember_T *if_ms = ifcl->class_obj_members;
    ocmember_T *cl_ms = (ocmember_T *)(objmembers_gap->ga_data);
    int cl_count = objmembers_gap->ga_len;
    for (int if_i = 0; if_i < if_count; ++if_i)
    {
	if (!intf_variable_present(intf_class_name, &if_ms[if_i], cl_ms,
							cl_count, extends_cl))
	{
	    semsg(_(e_variable_str_of_interface_str_not_implemented),
		    if_ms[if_i].ocm_name.string, intf_class_name);
	    return FALSE;
	}
    }

    return TRUE;
}

/*
 * Returns TRUE if the method signature of "if_method" of interface
 * "intf_name" and "cl_method" matches.
 */
    static int
intf_method_type_matches(
    ufunc_T	*if_method,
    ufunc_T	*cl_method,
    char_u	*intf_name)
{
    where_T where = WHERE_INIT;

    // A generic method must have the same number of type variables, like
    // when overriding a method, see validate_extends_generic_method().
    if (cl_method->uf_generic_argcount != if_method->uf_generic_argcount)
    {
	semsg(_(e_type_var_count_of_method_str_differs_from_interface_str),
						cl_method->uf_name, intf_name);
	return FALSE;
    }

    // Ensure the type is matching.
    where.wt_func_name = (char *)if_method->uf_name;
    where.wt_kind = WT_METHOD;
    if (check_type(if_method->uf_func_type, cl_method->uf_func_type, TRUE,
								where) == FAIL)
	return FALSE;

    return TRUE;
}

/*
 * Returns TRUE if the method "if_ufunc" of interface "intf_name" is present in
 * the list of methods in "cl_fp" or in the parent lineage of one of the
 * extended classes in "extends_cl".
 */
    static int
intf_method_present(
    ufunc_T *if_ufunc,
    ufunc_T **cl_fp,
    int	    cl_count,
    class_T *extends_cl,
    char_u  *intf_name)
{
    int		method_present  = FALSE;

    for (int cl_i = 0; cl_i < cl_count; ++cl_i)
    {
	if (STRCMP(if_ufunc->uf_name, cl_fp[cl_i]->uf_name) == 0)
	{
	    // Ensure the type is matching.
	    if (!intf_method_type_matches(if_ufunc, cl_fp[cl_i], intf_name))
		return FALSE;
	    method_present = TRUE;
	    break;
	}
    }

    if (!method_present && extends_cl != NULL)
    {
	ufunc_T **ext_cl_fp = (ufunc_T **)(extends_cl->class_obj_methods);
	int	ext_cl_count = extends_cl->class_obj_method_count;
	return intf_method_present(if_ufunc, ext_cl_fp, ext_cl_count,
					extends_cl->class_extends, intf_name);
    }

    return method_present;
}

/*
 * Validate that a new class implements all the class/instance methods in the
 * interface "ifcl".  The new class methods are in "classfunctions_gap" and the
 * new object methods are in "objmemthods_gap".  Also validates the method
 * types.
 * Returns TRUE if all the interface class/object methods are implemented in
 * the new class.
 */
    static int
validate_interface_methods(
    char_u	*intf_class_name,
    class_T	*ifcl,
    garray_T	*objmethods_gap,
    class_T	*extends_cl)
{
    int if_count = ifcl->class_obj_method_count;
    if (if_count == 0)
	return TRUE;

    ufunc_T **if_fp = ifcl->class_obj_methods;
    ufunc_T **cl_fp = (ufunc_T **)(objmethods_gap->ga_data);
    int cl_count = objmethods_gap->ga_len;
    for (int if_i = 0; if_i < if_count; ++if_i)
    {
	char_u	*if_name = if_fp[if_i]->uf_name;

	if (!intf_method_present(if_fp[if_i], cl_fp, cl_count, extends_cl,
							    intf_class_name))
	{
	    semsg(_(e_method_str_of_interface_str_not_implemented),
		    if_name, intf_class_name);
	    return FALSE;
	}
    }

    return TRUE;
}

/*
 * Validate all the "implements" classes when creating the new class "cl".
 * The classes are returned in "intf_classes".  The class functions, class
 * members, object methods and object members in the new class are in
 * "classfunctions_gap", "classmembers_gap", "objmethods_gap", and
 * "objmembers_gap" respectively.
 */
    static int
validate_implements_classes(
    class_T	*cl,
    garray_T	*impl_gap,
    garray_T	*intf_classes_gap,
    garray_T	*objmethods_gap,
    garray_T	*objmembers_gap,
    class_T	*extends_cl)
{
    int		success = TRUE;

    for (int i = 0; i < impl_gap->ga_len && success; ++i)
    {
	char_u *impl = ((char_u **)impl_gap->ga_data)[i];
	typval_T tv;
	tv.v_type = VAR_UNKNOWN;
	// Check the class is an interface before creating a concrete class of
	// a generic class, see validate_extends_class().
	if (eval_variable_import(impl, &tv, EVAL_VAR_NO_GENERIC) == FAIL)
	{
	    semsg(_(e_interface_name_not_found_str), impl);
	    success = FALSE;
	    break;
	}

	if (tv.v_type != VAR_CLASS
		|| tv.vval.v_class == NULL
		|| !IS_INTERFACE(tv.vval.v_class))
	{
	    semsg(_(e_not_valid_interface_str), impl);
	    success = FALSE;
	    clear_tv(&tv);
	    break;
	}

	if (eval_class_with_type_args(impl, &tv,
				    e_interface_name_not_found_str) == FAIL)
	{
	    success = FALSE;
	    break;
	}

	class_T *ifcl = tv.vval.v_class;
	if (ga_grow(intf_classes_gap, 1) == FAIL)
	{
	    success = FALSE;
	    clear_tv(&tv);
	    break;
	}
	((class_T **)intf_classes_gap->ga_data)[intf_classes_gap->ga_len]
								= ifcl;
	intf_classes_gap->ga_len++;
	++ifcl->class_refcount;

	// check the variables of the interface match the members of the class
	success = validate_interface_variables(impl, ifcl, objmembers_gap,
								extends_cl);
	clear_tv(&tv);
    }

    if (!success)
	return FALSE;

    // check if the functions/methods of the interface match the
    // functions/methods of the class.  A method may return the new class
    // where an interface or the parent class is expected, temporarily set
    // them in "cl" to make the type check work.
    cl->class_interfaces_cl = (class_T **)intf_classes_gap->ga_data;
    cl->class_interface_count = intf_classes_gap->ga_len;
    cl->class_extends = extends_cl;
    for (int i = 0; i < impl_gap->ga_len && success; ++i)
	success = validate_interface_methods(
		((char_u **)impl_gap->ga_data)[i],
		((class_T **)intf_classes_gap->ga_data)[i], objmethods_gap,
		extends_cl);
    cl->class_interfaces_cl = NULL;
    cl->class_interface_count = 0;
    cl->class_extends = NULL;

    return success;
}

/*
 * Returns TRUE if the interface class "ifcl" is already present in the
 * "intf_classes_gap" grow array.
 */
    static int
is_interface_class_present(garray_T *intf_classes_gap, class_T *ifcl)
{
    for (int j = 0; j < intf_classes_gap->ga_len; j++)
    {
	if (((class_T **)intf_classes_gap->ga_data)[j] == ifcl)
	    return TRUE;
    }

    return FALSE;
}

/*
 * Add interface "ifcl" from a super class to "intf_classes_gap" and the class
 * name to "impl_gap".
 */
    static int
add_interface_from_super_class(
    class_T	*ifcl,
    garray_T	*impl_gap,
    garray_T	*intf_classes_gap)
{
    char_u	*intf_name;

    // Add the interface name to "impl_gap"
    intf_name = vim_strnsave(ifcl->class_name.string, ifcl->class_name.length);
    if (intf_name == NULL)
	return FALSE;

    if (ga_grow(impl_gap, 1) == FAIL)
	goto fail;

    char_u **intf_names = (char_u **)impl_gap->ga_data;
    intf_names[impl_gap->ga_len] = intf_name;
    impl_gap->ga_len++;

    // Add the interface class to "intf_classes_gap"
    if (ga_grow(intf_classes_gap, 1) == FAIL)
    {
	--impl_gap->ga_len;
	goto fail;
    }

    class_T **intf_classes = (class_T **)intf_classes_gap->ga_data;
    intf_classes[intf_classes_gap->ga_len] = ifcl;
    intf_classes_gap->ga_len++;
    ++ifcl->class_refcount;

    return TRUE;
fail:
    vim_free(intf_name);
    return FALSE;
}

/*
 * Add "super" class interfaces to "intf_classes_gap" (if not present already)
 * Add the interface class names to "impl_gap".
 */
    static int
add_super_class_interfaces(
    class_T	*super,
    garray_T	*impl_gap,
    garray_T	*intf_classes_gap)
{
    // Iterate through all the interfaces implemented by "super"
    for (int i = 0; i < super->class_interface_count; i++)
    {
	class_T	*ifcl = super->class_interfaces_cl[i];

	if (!is_interface_class_present(intf_classes_gap, ifcl)
		&& !add_interface_from_super_class(ifcl, impl_gap,
							    intf_classes_gap))
	    return FALSE;
    }

    return TRUE;
}

/*
 * Check no function argument name is used as a class member.
 * (Object members are always accessed with "this." prefix, so no need
 * to check them.)
 */
    static int
check_func_arg_names(
    garray_T	*classfunctions_gap,
    garray_T	*objmethods_gap,
    garray_T	*classmembers_gap)
{
    // loop 1: class functions, loop 2: object methods
    for (int loop = 1; loop <= 2; ++loop)
    {
	garray_T *gap = loop == 1 ? classfunctions_gap : objmethods_gap;

	for (int fi = 0; fi < gap->ga_len; ++fi)
	{
	    ufunc_T *uf = ((ufunc_T **)gap->ga_data)[fi];

	    for (int i = 0; i < uf->uf_args.ga_len; ++i)
	    {
		char_u *aname = ((char_u **)uf->uf_args.ga_data)[i];
		garray_T *mgap = classmembers_gap;

		// Check all the class member names
		for (int mi = 0; mi < mgap->ga_len; ++mi)
		{
		    char_u *mname =
				((ocmember_T *)mgap->ga_data + mi)->ocm_name.string;
		    if (STRCMP(aname, mname) == 0)
		    {
			if (uf->uf_script_ctx.sc_sid > 0)
			    SOURCING_LNUM = uf->uf_script_ctx.sc_lnum;

			semsg(_(e_argument_already_declared_in_class_str),
				aname);

			return FALSE;
		    }
		}
	    }
	}
    }

    return TRUE;
}

/*
 * Returns TRUE if 'varname' is a reserved keyword name
 */
    static int
is_reserved_varname(char_u *varname, char_u *varname_end)
{
    int reserved = FALSE;
    char_u save_varname_end = *varname_end;
    *varname_end = NUL;

    reserved = check_reserved_name(varname, FALSE) == FAIL;

    *varname_end = save_varname_end;

    return reserved;
}

/*
 * Returns TRUE if the variable "varname" is already defined either as a class
 * variable or as an object variable.
 */
    static int
is_duplicate_variable(
    garray_T	*class_members,
    garray_T	*obj_members,
    char_u	*varname,
    char_u	*varname_end)
{
    // Note: the .string field may point to a string longer than the .length
    // field.  So we need to use STRNCMP() to compare it.
    string_T	pstr = {varname, (size_t)(varname_end - varname)};
    int		dup = FALSE;
    bool	p_protected = false;

    // Step over a leading '_'.
    if (*pstr.string == '_')
    {
	pstr.string++;
	pstr.length--;
	p_protected = true;
    }

    // loop == 1: class variables, loop == 2: object variables
    for (int loop = 1; loop <= 2; loop++)
    {
	garray_T    *vgap = (loop == 1) ? class_members : obj_members;
	for (int i = 0; i < vgap->ga_len; ++i)
	{
	    ocmember_T *m = ((ocmember_T *)vgap->ga_data) + i;
	    string_T	qstr = {m->ocm_name.string, m->ocm_name.length};
	    bool	q_protected = false;

	    // Step over a leading '_'.
	    if (*qstr.string == '_')
	    {
		qstr.string++;
		qstr.length--;
		q_protected = true;
	    }

	    if (pstr.length == qstr.length
		&& STRNCMP(pstr.string, qstr.string, pstr.length) == 0)
	    {
		char_u	save_c = *varname_end;

		*varname_end = NUL;
		if (p_protected != q_protected)
		    semsg(_(e_public_and_protected_member_have_same_name_str_str),
					       pstr.string, pstr.string);
		else
		    semsg(_(e_duplicate_variable_str), varname);
		*varname_end = save_c;
		dup = TRUE;
		break;
	    }
	}
    }

    return dup;
}

/*
 * Returns TRUE if the method "name" is already defined.
 */
    static int
is_duplicate_method(
    garray_T	*classmethods_gap,
    garray_T	*objmethods_gap,
    char_u	*name)
{
    char_u *pstr = (*name == '_') ? name + 1 : name;

    // loop 1: class methods, loop 2: object methods
    for (int loop = 1; loop <= 2; loop++)
    {
	garray_T *fgap = (loop == 1) ? classmethods_gap : objmethods_gap;
	for (int i = 0; i < fgap->ga_len; ++i)
	{
	    char_u	*n = ((ufunc_T **)fgap->ga_data)[i]->uf_name;
	    char_u	*qstr = *n == '_' ? n + 1 : n;
	    if (STRCMP(pstr, qstr) == 0)
	    {
		semsg(_(e_duplicate_function_str), name);
		return TRUE;
	    }
	}
    }

    return FALSE;
}

/*
 * Returns TRUE if the constructor is valid.
 */
    static int
is_valid_constructor(ufunc_T *uf, int is_abstract, int has_static)
{
    // Constructors are not allowed in abstract classes.
    if (is_abstract)
    {
	emsg(_(e_cannot_define_new_method_in_abstract_class));
	return FALSE;
    }
    // A constructor is always static, no need to define it so.
    if (has_static)
    {
	emsg(_(e_cannot_define_new_method_as_static));
	return FALSE;
    }
    // A return type should not be specified for the new()
    // constructor method.
    if (uf->uf_ret_type->tt_type != VAR_VOID)
    {
	emsg(_(e_cannot_use_a_return_type_with_new_method));
	return FALSE;
    }
    return TRUE;
}

/*
 * Returns TRUE if 'uf' is a supported builtin method and has the correct
 * method signature.
 */
    static int
object_check_builtin_method_sig(ufunc_T *uf)
{
    char_u  *name = uf->uf_name;
    int	    valid = FALSE;
    type_T  method_sig;
    type_T  method_rt;
    where_T where = WHERE_INIT;

    // validate the method signature
    CLEAR_FIELD(method_sig);
    CLEAR_FIELD(method_rt);
    method_sig.tt_type = VAR_FUNC;

    if (STRCMP(name, "len") == 0)
    {
	// def __len(): number
	method_rt.tt_type = VAR_NUMBER;
	method_sig.tt_member = &method_rt;
	valid = TRUE;
    }
    else if (STRCMP(name, "empty") == 0)
    {
	// def __empty(): bool
	method_rt.tt_type = VAR_BOOL;
	method_sig.tt_member = &method_rt;
	valid = TRUE;
    }
    else if (STRCMP(name, "string") == 0)
    {
	// def __string(): string
	method_rt.tt_type = VAR_STRING;
	method_sig.tt_member = &method_rt;
	valid = TRUE;
    }
    else
	semsg(_(e_builtin_object_method_str_not_supported), uf->uf_name);

    where.wt_func_name = (char *)uf->uf_name;
    where.wt_kind = WT_METHOD;
    if (valid && !check_type(&method_sig, uf->uf_func_type, TRUE, where))
	valid = FALSE;

    return valid;
}

/*
 * Returns TRUE if "funcname" is a supported builtin object method name
 */
    int
is_valid_builtin_obj_methodname(char_u *funcname)
{
    switch (funcname[0])
    {
	case 'e':
	    return STRNCMP(funcname, "empty", 5) == 0;

	case 'l':
	    return STRNCMP(funcname, "len", 3) == 0;

	case 'n':
	    return STRNCMP(funcname, "new", 3) == 0;

	case 's':
	    return STRNCMP(funcname, "string", 6) == 0;
    }

    return FALSE;
}


/*
 * Returns the builtin method "name" in object "obj".  Returns NULL if the
 * method is not found.
 */
    ufunc_T *
class_get_builtin_method(
    class_T		*cl,
    class_builtin_T	builtin_method,
    int			*method_idx)
{
    *method_idx = -1;

    if (cl == NULL)
	return NULL;

    *method_idx = cl->class_builtin_methods[builtin_method];
    return *method_idx != -1 ? cl->class_obj_methods[*method_idx] : NULL;
}

/*
 * Update the interface class lookup table for the member index on the
 * interface to the member index in the class implementing the interface.
 * And a lookup table for the object method index on the interface
 * to the object method index in the class implementing the interface.
 * This is also used for updating the lookup table for the extended class
 * hierarchy.
 */
    static int
update_member_method_lookup_table(
    class_T	*ifcl,
    class_T	*cl,
    garray_T	*objmethods,
    int		pobj_method_offset)
{
    if (ifcl == NULL)
	return OK;

    // Table for members.
    itf2class_T *if2cl = alloc_clear(sizeof(itf2class_T)
				+ ifcl->class_obj_member_count * sizeof(int));
    if (if2cl == NULL)
	return FAIL;
    if2cl->i2c_next = ifcl->class_itf2class;
    ifcl->class_itf2class = if2cl;
    if2cl->i2c_class = cl;
    if2cl->i2c_is_method = FALSE;

    for (int if_i = 0; if_i < ifcl->class_obj_member_count; ++if_i)
    {
	char_u  *ocm_name = ifcl->class_obj_members[if_i].ocm_name.string;

	for (int cl_i = 0; cl_i < cl->class_obj_member_count; ++cl_i)
	{
	    if (STRCMP(ocm_name, cl->class_obj_members[cl_i].ocm_name.string) == 0)
	    {
		int *table = (int *)(if2cl + 1);
		table[if_i] = cl_i;
		break;
	    }
	}
    }

    // Table for methods.
    if2cl = alloc_clear(sizeof(itf2class_T)
				+ ifcl->class_obj_method_count * sizeof(int));
    if (if2cl == NULL)
	return FAIL;
    if2cl->i2c_next = ifcl->class_itf2class;
    ifcl->class_itf2class = if2cl;
    if2cl->i2c_class = cl;
    if2cl->i2c_is_method = TRUE;

    for (int if_i = 0; if_i < ifcl->class_obj_method_count; ++if_i)
    {
	int	done = FALSE;
	char_u	*if_name = ifcl->class_obj_methods[if_i]->uf_name;

	for (int cl_i = 0; cl_i < objmethods->ga_len; ++cl_i)
	{
	    if (STRCMP(if_name,
			((ufunc_T **)objmethods->ga_data)[cl_i]->uf_name) == 0)
	    {
		int *table = (int *)(if2cl + 1);
		table[if_i] = cl_i;
		done = TRUE;
		break;
	    }
	}

	// extended class object method is not overridden by the child class.
	// Keep the method declared in one of the parent classes in the
	// lineage.
	if (!done)
	{
	    // If "ifcl" is not the immediate parent of "cl", then search in
	    // the intermediate parent classes.
	    if (cl->class_extends != ifcl)
	    {
		class_T		*parent = cl->class_extends;
		int		method_offset = objmethods->ga_len;

		while (!done && parent != NULL && parent != ifcl)
		{
		    for (int cl_i = 0;
			    cl_i < parent->class_obj_method_count_child; ++cl_i)
		    {
			if (STRCMP(if_name,
				    parent->class_obj_methods[cl_i]->uf_name)
				== 0)
			{
			    int *table = (int *)(if2cl + 1);
			    table[if_i] = method_offset + cl_i;
			    done = TRUE;
			    break;
			}
		    }
		    method_offset += parent->class_obj_method_count_child;
		    parent = parent->class_extends;
		}
	    }

	    if (!done)
	    {
		int *table = (int *)(if2cl + 1);
		table[if_i] = pobj_method_offset + if_i;
	    }
	}
    }

    return OK;
}

/*
 * Update the member and object method lookup tables for a new class in the
 * interface class.
 * For each interface add a lookup table for the member index on the interface
 * to the member index in the new class.  And a lookup table for the object
 * method index on the interface to the object method index in the new class.
 */
    static int
add_lookup_tables(class_T *cl, class_T *extends_cl, garray_T *objmethods_gap)
{
    // update the lookup table for all the implemented interfaces
    for (int i = 0; i < cl->class_interface_count; ++i)
    {
	class_T *ifcl = cl->class_interfaces_cl[i];

	// update the lookup table for this interface and all its super
	// interfaces.
	while (ifcl != NULL)
	{
	    if (update_member_method_lookup_table(ifcl, cl, objmethods_gap,
								0) == FAIL)
		return FAIL;
	    ifcl = ifcl->class_extends;
	}
    }

    // Update the lookup table for the extended class, if any
    if (extends_cl != NULL)
    {
	class_T		*pclass = extends_cl;
	int		pobj_method_offset = objmethods_gap->ga_len;

	// Update the entire lineage of extended classes.
	while (pclass != NULL)
	{
	    if (update_member_method_lookup_table(pclass, cl,
			objmethods_gap, pobj_method_offset) == FAIL)
		return FAIL;

	    pobj_method_offset += pclass->class_obj_method_count_child;
	    pclass = pclass->class_extends;
	}
    }

    return OK;
}

/*
 * Add class members to a new class.  Allocate a typval for each class member
 * and initialize it.
 */
    static int
add_class_members(class_T *cl, exarg_T *eap, garray_T *type_list_gap)
{
    // Allocate a typval for each class member and initialize it.
    // For a concrete class of a generic class it was already allocated.
    if (cl->class_members_tv == NULL)
    {
	cl->class_members_tv = ALLOC_CLEAR_MULT(typval_T,
					    cl->class_class_member_count);
	if (cl->class_members_tv == NULL)
	    return FAIL;
    }

    // The class variables of a generic class are not used, the types are
    // not known yet.  Each concrete class initializes its own class
    // variables.
    if (IS_GENERIC_CLASS(cl))
	return OK;

    for (int i = 0; i < cl->class_class_member_count; ++i)
    {
	ocmember_T	*m = &cl->class_class_members[i];
	typval_T	*tv = &cl->class_members_tv[i];
	if (m->ocm_init != NULL)
	{
	    sctx_T	save_current_sctx = current_sctx;

	    current_sctx = m->ocm_init_sctx;
	    typval_T *etv = eval_expr(m->ocm_init, eap);
	    current_sctx = save_current_sctx;
	    if (etv == NULL)
		return FAIL;

	    // The type of a concrete class variable of a generic class is
	    // only known now.  The error mentions "Class<type>.name".
	    if (cl->class_generic_base != NULL)
	    {
		size_t	len = cl->class_name.length
						    + m->ocm_name.length + 2;
		char	*vname = alloc(len);
		where_T	where = WHERE_INIT;
		int	r;

		if (vname != NULL)
		{
		    vim_snprintf(vname, len, "%s.%s", cl->class_name.string,
							m->ocm_name.string);
		    where.wt_func_name = vname;
		    where.wt_kind = WT_MEMBER;
		}
		r = check_typval_type(m->ocm_type, etv, where);
		vim_free(vname);
		if (r == FAIL)
		{
		    free_tv(etv);
		    return FAIL;
		}
	    }

	    if (m->ocm_type->tt_type == VAR_ANY
		    && !(m->ocm_flags & OCMFLAG_HAS_TYPE)
		    && etv->v_type != VAR_SPECIAL)
		// If the member variable type is not yet set, then use
		// the initialization expression type.
		m->ocm_type = typval2type(etv, get_copyID(),
			type_list_gap,
			TVTT_DO_MEMBER|TVTT_MORE_SPECIFIC);
	    *tv = *etv;
	    vim_free(etv);
	}
	else
	{
	    // TODO: proper default value
	    tv->v_type = m->ocm_type->tt_type;
	    tv->vval.v_string = NULL;
	}
	set_tv_type(tv, m->ocm_type);
	if (m->ocm_flags & OCMFLAG_CONST)
	    item_lock(tv, DICT_MAXNEST, TRUE, TRUE);
    }

    return OK;
}

/*
 * Add a default constructor method (new()) to the class "cl".
 * Returns FAIL when out of memory.
 */
    static int
add_default_constructor(
    class_T	*cl,
    garray_T	*classfunctions_gap,
    garray_T	*type_list_gap)
{
    garray_T	fga;
    int		is_enum = IS_ENUM(cl);
    size_t	len = 30;

    // Allocate the space for the text first, appending cannot fail then.
    for (int i = 0; i < cl->class_obj_member_count; ++i)
	len += cl->class_obj_members[i].ocm_name.length + 20;
    ga_init2(&fga, 1, 1000);
    if (ga_grow(&fga, (int)len) == FAIL)
	return FAIL;
    GA_CONCAT_LITERAL(&fga, "new(");
    for (int i = 0; i < cl->class_obj_member_count; ++i)
    {
	if (i < 2 && is_enum)
	    // The first two object variables in an enum are the enum value
	    // name and ordinal.  Don't initialize these object variables in
	    // the default constructor as they are already initialized right
	    // after creating the object.
	    continue;

	if (i > (is_enum ? 2 : 0))
	    GA_CONCAT_LITERAL(&fga, ", ");
	GA_CONCAT_LITERAL(&fga, "this.");
	ocmember_T *m = cl->class_obj_members + i;
	ga_concat_len(&fga, (char_u *)m->ocm_name.string, m->ocm_name.length);
	GA_CONCAT_LITERAL(&fga, " = v:none");
    }
    GA_CONCAT_LITERAL(&fga, ")\nenddef\n");
    ga_append(&fga, NUL);

    exarg_T fea;
    CLEAR_FIELD(fea);
    fea.cmdidx = CMD_def;
    fea.cmd = fea.arg = fga.ga_data;

    garray_T lines_to_free;
    ga_init2(&lines_to_free, sizeof(char_u *), 50);

    ufunc_T *nf = define_function(&fea, NULL, &lines_to_free, CF_CLASS,
			    cl->class_obj_members, cl->class_obj_member_count,
			    NULL);

    ga_clear_strings(&lines_to_free);
    vim_free(fga.ga_data);

    if (nf == NULL)
	return FAIL;
    if (ga_grow(classfunctions_gap, 1) == FAIL)
    {
	func_clear_free(nf, FALSE);
	return FAIL;
    }
    ((ufunc_T **)classfunctions_gap->ga_data)[classfunctions_gap->ga_len]
									= nf;
    ++classfunctions_gap->ga_len;

    nf->uf_flags |= FC_NEW;
    nf->uf_ret_type = get_type_ptr(type_list_gap);
    if (nf->uf_ret_type == NULL)
	return FAIL;
    nf->uf_ret_type->tt_type = VAR_OBJECT;
    nf->uf_ret_type->tt_class = cl;
    nf->uf_ret_type->tt_argcount = 0;
    nf->uf_ret_type->tt_args = NULL;
    return OK;
}

/*
 * Add the class methods and object methods to the new class "cl".
 * When extending a class "extends_cl", add the instance methods from the
 * parent class also.
 * Returns OK on success and FAIL on memory allocation failure.
 */
    static int
add_classfuncs_objmethods(
    class_T	*cl,
    class_T	*extends_cl,
    garray_T	*classfunctions_gap,
    garray_T	*objmethods_gap)
{
    // loop 1: class functions, loop 2: object methods
    for (int loop = 1; loop <= 2; ++loop)
    {
	garray_T	*gap = loop == 1 ? classfunctions_gap : objmethods_gap;
	int		*fcount = loop == 1 ? &cl->class_class_function_count
						: &cl->class_obj_method_count;
	ufunc_T		***fup = loop == 1 ? &cl->class_class_functions
						: &cl->class_obj_methods;

	int parent_count = 0;
	if (extends_cl != NULL)
	    // Include object methods from the parent.
	    // Don't include the parent class methods.
	    parent_count = loop == 1
				? 0
				: extends_cl->class_obj_method_count;

	int count = parent_count + gap->ga_len;
	*fcount = 0;
	if (count == 0)
	{
	    *fup = NULL;
	    continue;
	}
	*fup = ALLOC_MULT(ufunc_T *, count);
	if (*fup == NULL)
	    return FAIL;
	// Only the moved functions, a copy may fail below.
	*fcount = gap->ga_len;

	if (gap->ga_len != 0)
	    mch_memmove(*fup, gap->ga_data, sizeof(ufunc_T *) * gap->ga_len);
	VIM_CLEAR(gap->ga_data);
	if (loop == 1)
	    cl->class_class_function_count_child = gap->ga_len;
	else
	    cl->class_obj_method_count_child = gap->ga_len;

	if (loop == 2)
	{
	    // Copy instance methods from the parent.

	    for (int i = 0; i < parent_count; ++i)
	    {
		// Can't use the same parent function, because "uf_class" is
		// different and compilation will have a different result.
		// Put them after the functions in the current class, object
		// methods may be overruled, then "super.Method()" is used to
		// find a method from the parent.
		ufunc_T *pf = (extends_cl->class_obj_methods)[i];
		ufunc_T *nf = copy_function(pf, 0);
		if (nf == NULL)
		    return FAIL;
		(*fup)[gap->ga_len + i] = nf;
		++*fcount;

		// The types of a generic method use the type variables of the
		// parent method, make them use the type variables of the copy.
		if (IS_GENERIC_FUNC(nf) && pf->uf_func_type != NULL
			&& update_func_generic_types(NULL, NULL,
							     pf, nf) == FAIL)
		    return FAIL;

		// If the child class overrides a function from the parent
		// the signature must be equal.
		char_u *pname = pf->uf_name;
		for (int ci = 0; ci < gap->ga_len; ++ci)
		{
		    ufunc_T *cf = (*fup)[ci];
		    char_u *cname = cf->uf_name;
		    if (STRCMP(pname, cname) == 0)
		    {
			where_T where = WHERE_INIT;
			where.wt_func_name = (char *)pname;
			where.wt_kind = WT_METHOD;
			(void)check_type(pf->uf_func_type, cf->uf_func_type,
								TRUE, where);
		    }
		}
	    }
	}

	// Set the class pointer on all the functions and object methods.
	for (int i = 0; i < *fcount; ++i)
	{
	    ufunc_T *fp = (*fup)[i];
	    fp->uf_class = cl;
	    if (i < gap->ga_len)
		fp->uf_defclass = cl;
	    if (loop == 2)
		fp->uf_flags |= FC_OBJECT;
	}

	ga_clear(gap);
    }

    return OK;
}

/*
 * Update the index of object methods called by builtin functions.
 */
    static void
update_builtin_method_index(class_T *cl)
{
    int	i;

    for (i = 0; i < CLASS_BUILTIN_MAX; i++)
	cl->class_builtin_methods[i] = -1;

    for (i = 0; i < cl->class_obj_method_count; i++)
    {
	ufunc_T *uf = cl->class_obj_methods[i];

	if (cl->class_builtin_methods[CLASS_BUILTIN_STRING] == -1
		&& STRCMP(uf->uf_name, "string") == 0)
	    cl->class_builtin_methods[CLASS_BUILTIN_STRING] = i;
	else if (cl->class_builtin_methods[CLASS_BUILTIN_EMPTY] == -1 &&
		STRCMP(uf->uf_name, "empty") == 0)
	    cl->class_builtin_methods[CLASS_BUILTIN_EMPTY] = i;
	else if (cl->class_builtin_methods[CLASS_BUILTIN_LEN] == -1 &&
		STRCMP(uf->uf_name, "len") == 0)
	    cl->class_builtin_methods[CLASS_BUILTIN_LEN] = i;
    }
}

/*
 * Return the end of the class name starting at "arg".  Valid characters in a
 * class name are alphanumeric characters and "_".  Also handles imported class
 * names and type arguments.  Returns NULL if the type arguments are invalid,
 * an error was given then.
 */
    static char_u *
find_class_name_end(char_u *arg)
{
    char_u *end = arg;

    while (ASCII_ISALNUM(*end) || *end == '_'
	    || (*end == '.' && (ASCII_ISALNUM(end[1]) || end[1] == '_')))
	++end;

    if (*end == '<' && skip_generic_type_args(&end) == FAIL)
	return NULL;	// error already given

    return end;
}

/*
 * Returns TRUE if the enum value "varname" is already defined.
 */
    static int
is_duplicate_enum(
    garray_T	*enum_gap,
    char_u	*varname,
    char_u	*varname_end)
{
    string_T	name = {varname, (size_t)(varname_end - varname)};  // Note: the .string field may
								    // point to a string longer
								    // than the .length field.
								    // So we need to use STRNCMP()
								    // to compare it.
    int		dup = FALSE;

    for (int i = 0; i < enum_gap->ga_len; ++i)
    {
	ocmember_T *m = ((ocmember_T *)enum_gap->ga_data) + i;

	if (name.length == m->ocm_name.length
	    && STRNCMP(name.string, m->ocm_name.string, name.length) == 0)
	{
	    char_u  save_c = *varname_end;

	    *varname_end = NUL;
	    semsg(_(e_duplicate_enum_str), varname);
	    *varname_end = save_c;
	    dup = TRUE;
	    break;
	}
    }

    return dup;
}

/*
 * "start" points at the '(' or '<' that begins the constructor call of an
 * enum value (e.g. "(1, 2)" or "<number>(1)").  Return a pointer just after
 * the matching ')' of the argument list, or NULL when the parentheses are
 * not balanced.  String literals are skipped so that brackets inside them do
 * not count.
 */
    static char_u *
enum_value_call_end(char_u *start)
{
    char_u	*p = start;
    int		depth = 0;

    // Optional generic type arguments "<...>".
    if (*p == '<')
    {
	for (; *p != NUL; ++p)
	{
	    if (*p == '<')
		++depth;
	    else if (*p == '>' && --depth == 0)
	    {
		++p;
		break;
	    }
	}
	if (depth != 0)
	    return NULL;
	p = skipwhite(p);
    }

    if (*p != '(')
	return NULL;

    for (; *p != NUL; ++p)
    {
	if (*p == '"' || *p == '\'')
	{
	    int	    quote = *p;

	    for (++p; *p != NUL; ++p)
	    {
		if (quote == '"' && *p == '\\' && p[1] != NUL)
		    ++p;
		else if (quote == '\'' && *p == '\'' && p[1] == '\'')
		    ++p;
		else if (*p == quote)
		    break;
	    }
	    if (*p == NUL)
		return NULL;
	}
	else if (*p == '(')
	    ++depth;
	else if (*p == ')' && --depth == 0)
	    return p + 1;
    }
    return NULL;
}

/*
 * Parse the enum values in "line" separated by comma and add them to "gap".
 * If the last enum value is found, then "enum_end" is set to TRUE.
 */
    static int
enum_parse_values(
    exarg_T	*eap,
    class_T	*en,
    char_u	*line,
    garray_T	*gap,
    int		*num_enum_values,
    int		*enum_end)
{
    evalarg_T	evalarg;
    char_u	*p = line;
    char_u	last_char = NUL;
    int		rc = OK;

    fill_evalarg_from_eap(&evalarg, eap, FALSE);

    int		did_emsg_before = did_emsg;
    while (*p != NUL)
    {
	// ignore comment
	if (*p == '#')
	    break;

	// A name starting with "_" would be a protected class variable.
	if (!eval_isnamec1(*p) || *p == '_')
	{
	    semsg(_(e_invalid_enum_value_declaration_str), p);
	    break;
	}

	char_u *eni_name_start = p;
	char_u *eni_name_end = to_name_end(p, FALSE);

	if (is_duplicate_enum(gap, eni_name_start, eni_name_end)
		|| is_reserved_varname(eni_name_start, eni_name_end))
	    break;

	// "values" is the class variable with the List of enum values
	if (eni_name_end - eni_name_start == 6
		&& STRNCMP(eni_name_start, "values", 6) == 0)
	{
	    semsg(_(e_duplicate_variable_str), "values");
	    break;
	}

	p = skipwhite(eni_name_end);

	char_u	*init_expr = NULL;
	if (*p == '(' || *p == '<')
	{
	    if (VIM_ISWHITE(p[-1]))
	    {
		semsg(_(e_no_white_space_allowed_before_str_str), "(", line);
		break;
	    }

	    char_u *expr_start, *expr_end;

	    p = eni_name_start;
	    if (skip_expr_concatenate(&p, &expr_start, &expr_end,
							    &evalarg) == FAIL)
		break;

	    while (*expr_start && *expr_start != '(' && *expr_start != '<')
		expr_start++;

	    // An enum value is "Name" or "Name(args)"; it must end at the
	    // ')' of the argument list.  A trailing expression (e.g.
	    // "A().name", "A()->Func()") would be stored as the value and
	    // make it something other than an enum object.
	    char_u *call_end = enum_value_call_end(expr_start);
	    if (call_end != NULL)
	    {
		char_u *trailing = skipwhite(call_end);
		if (trailing < expr_end && !vim9_comment_start(trailing))
		{
		    semsg(_(e_trailing_characters_str), trailing);
		    break;
		}
	    }

	    if (expr_end > expr_start)
		init_expr = vim_strnsave(expr_start, expr_end - expr_start);
	}

	// The initializer is "EnumName.new()" or "EnumName.new(args)".  The
	// arguments can be of any length.
	garray_T    initexpr_ga;
	ga_init2(&initexpr_ga, 1, 100);
	ga_concat_len(&initexpr_ga, en->class_name.string,
						    en->class_name.length);
	GA_CONCAT_LITERAL(&initexpr_ga, ".new");
	if (init_expr == NULL)
	    GA_CONCAT_LITERAL(&initexpr_ga, "()");
	else
	{
	    ga_concat(&initexpr_ga, init_expr);
	    vim_free(init_expr);
	}
	ga_append(&initexpr_ga, NUL);
	if (initexpr_ga.ga_data == NULL
		|| add_member(gap, eni_name_start, eni_name_end, FALSE,
				TRUE, TRUE, TRUE, &en->class_object_type,
				(char_u *)initexpr_ga.ga_data) == FAIL)
	{
	    ga_clear(&initexpr_ga);
	    break;
	}

	++*num_enum_values;

	// Remember the character after the enum value.  When it is a comment
	// the enum value list ends here, even when an earlier enum value in
	// the same line was followed by a comma.
	last_char = *p;

	if (*p != NUL && *p != ',')
	    break;

	if (*p == ',')
	{
	    if (!IS_WHITE_OR_NUL(p[1]))
	    {
		semsg(_(e_white_space_required_after_str_str), ",", line);
		break;
	    }
	    if (VIM_ISWHITE(p[-1]))
	    {
		semsg(_(e_no_white_space_allowed_before_str_str), ",", line);
		break;
	    }
	    p = skipwhite(p + 1);
	}
    }

    p = skipwhite(p);

    if (*p != NUL && *p != '#')
    {
	if (did_emsg == did_emsg_before)
	    semsg(_(e_missing_comma_before_argument_str), p);
	rc = FAIL;
    }

    if (last_char != ',')
	// last enum value should not be terminated by ","
	*enum_end = TRUE;

    // Free the memory pointed by expr_start.
    clear_evalarg(&evalarg, NULL);

    return rc;
}

/*
 * Add the "values" class variable (List of enum value objects) to the enum
 * class "en"
 */
    static int
enum_add_values_member(
    class_T	*en,
    garray_T	*gap,
    int		num_enum_values,
    garray_T	*type_list_gap)
{
    garray_T	fga;
    int		rc = FAIL;

    ga_init2(&fga, 1, 1000);
    GA_CONCAT_LITERAL(&fga, "[");
    for (int i = 0; i < num_enum_values; ++i)
    {
	ocmember_T *m = ((ocmember_T *)gap->ga_data) + i;

	if (i > 0)
	    GA_CONCAT_LITERAL(&fga, ", ");
	ga_concat_len(&fga, en->class_name.string, en->class_name.length);
	GA_CONCAT_LITERAL(&fga, ".");
	ga_concat_len(&fga, (char_u *)m->ocm_name.string, m->ocm_name.length);
    }
    GA_CONCAT_LITERAL(&fga, "]");
    ga_append(&fga, NUL);

    char_u *varname = (char_u *)"values";

    type_T *type = get_type_ptr(type_list_gap);
    if (type == NULL)
	goto done;

    type->tt_type = VAR_LIST;
    type->tt_member = get_type_ptr(type_list_gap);
    if (type->tt_member == NULL)
	goto done;
    type->tt_member->tt_type = VAR_OBJECT;
    type->tt_member->tt_class = en;

    char_u *init_expr = vim_strnsave((char_u *)fga.ga_data, fga.ga_len);
    if (init_expr == NULL)
	goto done;
    rc = add_member(gap, varname, varname + 6, FALSE, FALSE, TRUE, TRUE, type,
								    init_expr);
    if (rc == FAIL)
	vim_free(init_expr);

done:
    vim_free(fga.ga_data);

    return rc;
}

/*
 * Clear the constructor method names in a enum class, so that an enum class
 * cannot be instantiated.
 */
    static void
enum_clear_constructors(class_T *en)
{
    for (int i = 0; i < en->class_class_function_count; ++i)
    {
	ufunc_T *fp = en->class_class_functions[i];

	if (fp->uf_flags & FC_NEW)
	    *fp->uf_name = NUL;
    }
}

/*
 * Returns the index of the enum value of enum "en" that is being created:
 * the first one that is not set yet.  Returns -1 when all the enum values
 * exist, then no more enum value objects can be created.
 */
    int
enum_next_value_idx(class_T *en)
{
    if (en->class_members_tv == NULL)
	return -1;
    for (int i = 0; i < en->class_class_member_count; ++i)
    {
	// the enum values are followed by the "values" class variable
	if (STRCMP(en->class_class_members[i].ocm_name.string, "values") == 0)
	    break;
	if (en->class_members_tv[i].v_type == VAR_UNKNOWN)
	    return i;
    }
    return -1;
}

/*
 * Initialize the name and ordinal object variable in the enum value "enval" in
 * the enum "en".  These values are set during the enum value object creation.
 */
    void
enum_set_internal_obj_vars(class_T *en, object_T *enval)
{
    int	i = enum_next_value_idx(en);

    if (i < 0)
	// Not creating an enum value, e.g. when appending a new item to a
	// list of enums.  Skip setting the enum name and ordinal (as this is
	// a dummy enum object).
	return;

    // First object variable is the name
    ocmember_T *value_ocm = en->class_class_members + i;
    typval_T *name_tv = (typval_T *)(enval + 1);
    name_tv->v_type = VAR_STRING;
    name_tv->vval.v_string =
	vim_strnsave(value_ocm->ocm_name.string, value_ocm->ocm_name.length);

    // Second object variable is the ordinal
    typval_T *ord_tv = (typval_T *)(name_tv + 1);
    ord_tv->v_type = VAR_NUMBER;
    ord_tv->vval.v_number = i;
}

/*
 * Read the body up to ":endclass", ":endenum" or ":endinterface" and throw it
 * away.  Used while skipping.
 */
    static void
skip_class_body(exarg_T *eap)
{
    for (;;)
    {
	char_u	*theline = eap->ea_getline(':', eap->cookie, 0,
							  GETLINE_CONCAT_ALL);
	if (theline == NULL)
	    break;

	char_u	*p = theline;
	int	found;

	// skip ':' and blanks
	for (; VIM_ISWHITE(*p) || *p == ':'; ++p)
	    ;
	found = checkforcmd(&p, "endclass", 4)
			|| checkforcmd(&p, "endenum", 4)
			|| checkforcmd(&p, "endinterface", 5);
	vim_free(theline);
	if (found)
	    break;
    }
}

/*
 * Handle ":class" and ":abstract class" up to ":endclass".
 * Handle ":enum" up to ":endenum".
 * Handle ":interface" up to ":endinterface".
 */
    void
ex_class(exarg_T *eap)
{
    type_resolve_ctx_T	save_trctx;
    int		is_class = eap->cmdidx == CMD_class;
    int		is_abstract = eap->cmdidx == CMD_abstract;
    int		is_enum = eap->cmdidx == CMD_enum;
    int		added_enum_values = FALSE;
    int		is_interface;
    long	start_lnum = SOURCING_LNUM;
    char_u	*arg = eap->arg;
    generic_args_tab_T	gatab;
    int		is_generic = FALSE;

    if (eap->skip)
    {
	skip_class_body(eap);
	return;
    }

    // Restored at "cleanup" and when done, it is changed below.
    save_type_resolve_ctx(&save_trctx);

    if (is_abstract)
    {
	if (STRNCMP(arg, "class", 5) != 0 || !VIM_ISWHITE(arg[5]))
	{
	    semsg(_(e_invalid_argument_str), arg);
	    return;
	}
	arg = skipwhite(arg + 5);
	is_class = TRUE;
    }

    is_interface = !is_class && !is_enum;

    if (!current_script_is_vim9()
		|| (cmdmod.cmod_flags & CMOD_LEGACY)
		|| !getline_equal(eap->ea_getline, eap->cookie, getsourceline))
    {
	if (is_class)
	    emsg(_(e_class_can_only_be_defined_in_vim9_script));
	else if (is_enum)
	    emsg(_(e_enum_can_only_be_defined_in_vim9_script));
	else
	    emsg(_(e_interface_can_only_be_defined_in_vim9_script));
	return;
    }

    if (!ASCII_ISUPPER(*arg))
    {
	if (is_class)
	    semsg(_(e_class_name_must_start_with_uppercase_letter_str), arg);
	else if (is_enum)
	    semsg(_(e_enum_name_must_start_with_uppercase_letter_str), arg);
	else
	    semsg(_(e_interface_name_must_start_with_uppercase_letter_str),
									  arg);
	skip_class_body(eap);
	return;
    }
    char_u *name_end = find_name_end(arg, NULL, NULL, FNE_CHECK_START);
    if (!IS_WHITE_OR_NUL(*name_end) && *name_end != '<')
    {
	semsg(_(e_white_space_required_after_name_str), arg);
	skip_class_body(eap);
	return;
    }
    char_u *name_start = arg;

    generic_args_table_init(&gatab);

    if (*name_end == '<')
    {
	if (is_enum)
	{
	    *name_end = NUL;
	    semsg(_(e_enum_cannot_be_generic_str), name_start);
	    *name_end = '<';
	    skip_class_body(eap);
	    return;
	}

	// generic class
	char_u *class_name = vim_strnsave(name_start, name_end - name_start);
	if (class_name == NULL)
	{
	    skip_class_body(eap);
	    return;
	}
	arg = parse_generic_type_params(class_name, name_end, &gatab, NULL);
	vim_free(class_name);
	if (arg == NULL)
	{
	    generic_args_table_clear(&gatab);
	    skip_class_body(eap);
	    return;
	}
	if (!IS_WHITE_OR_NUL(*arg))
	{
	    semsg(_(e_white_space_required_after_name_str), arg);
	    generic_args_table_clear(&gatab);
	    skip_class_body(eap);
	    return;
	}
	is_generic = TRUE;
	arg = skipwhite(arg);
    }
    else
	arg = skipwhite(name_end);

    // Name for "extends BaseClass"
    char_u *extends = NULL;

    // Names for "implements SomeInterface"
    garray_T	ga_impl;
    ga_init2(&ga_impl, sizeof(char_u *), 5);

    while (*arg != NUL && *arg != '#' && *arg != '\n')
    {
	// TODO:
	//    specifies SomeInterface
	if (STRNCMP(arg, "extends", 7) == 0 && IS_WHITE_OR_NUL(arg[7]))
	{
	    if (is_enum)
	    {
		emsg(_(e_enum_cannot_extend_class));
		goto early_ret;
	    }
	    if (extends != NULL)
	    {
		emsg(_(e_duplicate_extends));
		goto early_ret;
	    }
	    arg = skipwhite(arg + 7);

	    char_u *end = find_class_name_end(arg);
	    if (end == NULL)
		goto early_ret;
	    if (!IS_WHITE_OR_NUL(*end))
	    {
		semsg(_(e_white_space_required_after_name_str), arg);
		goto early_ret;
	    }
	    extends = vim_strnsave(arg, end - arg);
	    if (extends == NULL)
		goto early_ret;

	    arg = skipwhite(end);
	}
	else if (STRNCMP(arg, "implements", 10) == 0
						   && IS_WHITE_OR_NUL(arg[10]))
	{
	    if (is_interface)
	    {
		emsg(_(e_interface_cannot_use_implements));
		goto early_ret;
	    }

	    if (ga_impl.ga_len > 0)
	    {
		emsg(_(e_duplicate_implements));
		goto early_ret;
	    }
	    arg = skipwhite(arg + 10);

	    for (;;)
	    {
		char_u *impl_end = find_class_name_end(arg);
		if (impl_end == NULL)
		    goto early_ret;
		if ((!IS_WHITE_OR_NUL(*impl_end) && *impl_end != ',')
			|| (*impl_end == ','
			    && !IS_WHITE_OR_NUL(*(impl_end + 1))))
		{
		    semsg(_(e_white_space_required_after_name_str), arg);
		    goto early_ret;
		}
		if (impl_end - arg == 0)
		{
		    emsg(_(e_missing_name_after_implements));
		    goto early_ret;
		}

		char_u *iname = vim_strnsave(arg, impl_end - arg);
		if (iname == NULL)
		    goto early_ret;
		for (int i = 0; i < ga_impl.ga_len; ++i)
		    if (STRCMP(((char_u **)ga_impl.ga_data)[i], iname) == 0)
		    {
			semsg(_(e_duplicate_interface_after_implements_str),
									iname);
			vim_free(iname);
			goto early_ret;
		    }
		if (ga_add_string(&ga_impl, iname) == FAIL)
		{
		    vim_free(iname);
		    goto early_ret;
		}
		if (*impl_end != ',')
		{
		    arg = skipwhite(impl_end);
		    break;
		}
		arg = skipwhite(impl_end + 1);
	    }
	}
	else
	{
	    if (*skipwhite(arg) == '<')
		semsg(_(e_no_white_space_allowed_before_str_str), "<", arg);
	    else
		semsg(_(e_trailing_characters_str), arg);
early_ret:
	    vim_free(extends);
	    ga_clear_strings(&ga_impl);
	    skip_class_body(eap);
	    generic_args_table_clear(&gatab);
	    return;
	}
    }

    garray_T	type_list;	    // list of pointers to allocated types
    ga_init2(&type_list, sizeof(type_T *), 10);

    // Growarray with class members declared in the class.
    garray_T classmembers;
    ga_init2(&classmembers, sizeof(ocmember_T), 10);

    // Growarray with functions declared in the class.
    garray_T classfunctions;
    ga_init2(&classfunctions, sizeof(ufunc_T *), 10);

    // Growarray with object members declared in the class.
    garray_T objmembers;
    ga_init2(&objmembers, sizeof(ocmember_T), 10);

    // Growarray with object methods declared in the class.
    garray_T objmethods;
    ga_init2(&objmethods, sizeof(ufunc_T *), 10);

    class_T *cl = NULL;
    class_T *extends_cl = NULL;  // class from "extends" argument
    int	    extends_cl_moved = FALSE;	// "extends_cl" moved to "cl"
    class_T **intf_classes = NULL;
    int	    intf_count = 0;	// number of items in "intf_classes"
    int	    num_enum_values = 0;

    cl = ALLOC_CLEAR_ONE(class_T);
    if (cl == NULL)
	goto cleanup;

    if (is_enum)
	cl->class_flags = CLASS_ENUM;
    else if (is_interface)
	cl->class_flags = CLASS_INTERFACE;
    else if (is_abstract)
	cl->class_flags = CLASS_ABSTRACT;
    cl->class_flags |= CLASS_INCOMPLETE;

    cl->class_refcount = 1;
    cl->class_name.length = (size_t)(name_end - name_start);
    cl->class_name.string = vim_strnsave(name_start, cl->class_name.length);
    if (cl->class_name.string == NULL)
    {
	// not added to the script variables yet
	VIM_CLEAR(cl);
	goto cleanup;
    }

    cl->class_type.tt_type = VAR_CLASS;
    cl->class_type.tt_class = cl;
    cl->class_object_type.tt_type = VAR_OBJECT;
    cl->class_object_type.tt_class = cl;

    set_type_resolve_ctx(cl, NULL);

    eap->ea_class = cl;

    if (is_generic)
	generic_class_init(cl, &gatab);

    // Add the class to the script-local variables.
    // TODO: handle other context, e.g. in a function
    // TODO: does uf_hash need to be cleared?
    typval_T tv;
    tv.v_type = VAR_CLASS;
    tv.vval.v_class = cl;
    SOURCING_LNUM = start_lnum;
    int rc = set_var_const(cl->class_name.string, 0, NULL, &tv, FALSE, 0, 0);
    if (rc == FAIL)
    {
	// Don't execute the body as commands.
	skip_class_body(eap);
	// "cl" was freed when clearing "tv"
	cl = NULL;
	goto cleanup;
    }

    if (is_enum)
    {
	// All the enum classes have the name and ordinal object variables.
	char_u *varname = (char_u *)"name";
	if (add_member(&objmembers, varname, varname + 4, FALSE, FALSE, TRUE,
		    TRUE, &t_string, NULL) == FAIL)
	    goto cleanup;

	varname = (char_u *)"ordinal";
	if (add_member(&objmembers, varname, varname + 7, FALSE, FALSE, TRUE,
		    TRUE, &t_number, NULL) == FAIL)
	    goto cleanup;
    }

    // "export class" gets used when creating the class, don't use "is_export"
    // for the items inside the class.
    is_export = FALSE;

    // When parsing an enum definition, this denotes whether all the enumerated
    // values are parsed or not.
    int		enum_end = FALSE;

    /*
     * Go over the body of the class/interface until "endclass" or
     * "endinterface" or "endenum" is found.
     */
    char_u *theline = NULL;
    int success = FALSE;
    for (;;)
    {
	vim_free(theline);
	theline = eap->ea_getline(':', eap->cookie, 0, GETLINE_CONCAT_ALL);
	if (theline == NULL)
	    break;
	char_u *line = skipwhite(theline);

	// Skip empty and comment lines.
	if (*line == NUL)
	    continue;
	if (*line == '#')
	{
	    if (vim9_bad_comment(line))
		break;
	    continue;
	}

	char_u *p = line;

	char	*end_name;
	int	shortlen;
	int	fullen;
	if (is_class)
	{
	    end_name = "endclass";
	    shortlen = 4;
	    fullen = 8;
	}
	else if (is_enum)
	{
	    end_name = "endenum";
	    shortlen = 4;
	    fullen = 7;
	}
	else
	{
	    end_name = "endinterface";
	    shortlen = 5;
	    fullen = 12;
	}

	// skip ':' and blanks
	for (; VIM_ISWHITE(*p) || *p == ':'; ++p)
	    ;
	char_u *cmd_start = p;
	if (checkforcmd(&p, end_name, shortlen))
	{
	    if (STRNCMP(cmd_start, end_name, fullen) != 0)
		semsg(_(e_command_cannot_be_shortened_str), cmd_start);
	    else if (*p == '|' || !ends_excmd2(line, p))
		semsg(_(e_trailing_characters_str), p);
	    else
		success = TRUE;
	    break;
	}

	int	wrong_endname = FALSE;
	if (is_class)
	    wrong_endname = checkforcmd(&p, "endinterface", 5)
					|| checkforcmd(&p, "endenum", 4);
	else if (is_enum)
	    wrong_endname = checkforcmd(&p, "endclass", 4)
					|| checkforcmd(&p, "endinterface", 5);
	else
	    wrong_endname = checkforcmd(&p, "endclass", 4)
					|| checkforcmd(&p, "endenum", 4);
	if (wrong_endname)
	{
	    semsg(_(e_invalid_command_str_expected_str), line, end_name);
	    break;
	}

	if (is_enum && !enum_end)
	{
	    // In an enum, all the enumerated values are at the beginning
	    // separated by comma.  The class and object variables/methods
	    // follow the values.
	    if (enum_parse_values(eap, cl, line, &classmembers,
					&num_enum_values, &enum_end) == FAIL)
		break;

	    if (enum_end)
	    {
		// Add the enum "values" class variable.
		enum_add_values_member(cl, &classmembers, num_enum_values,
							&type_list);
		added_enum_values = TRUE;
	    }
	    continue;
	}

	int has_public = FALSE;
	if (checkforcmd(&p, "public", 3))
	{
	    if (STRNCMP(line, "public", 6) != 0)
	    {
		semsg(_(e_command_cannot_be_shortened_str), line);
		break;
	    }
	    if (is_interface)
	    {
		emsg(_(e_public_variable_not_supported_in_interface));
		break;
	    }
	    has_public = TRUE;

	    if (STRNCMP(p, "def", 3) == 0)
	    {
		emsg(_(e_public_keyword_not_supported_for_method));
		break;
	    }

	    if (STRNCMP(p, "var", 3) != 0 && STRNCMP(p, "static", 6) != 0
		&& STRNCMP(p, "final", 5) != 0 && STRNCMP(p, "const", 5) != 0)
	    {
		emsg(_(e_public_must_be_followed_by_var_static_final_or_const));
		break;
	    }
	}

	int abstract_method = FALSE;
	char_u *pa = p;
	if (checkforcmd(&p, "abstract", 3))
	{
	    if (STRNCMP(pa, "abstract", 8) != 0)
	    {
		semsg(_(e_command_cannot_be_shortened_str), pa);
		break;
	    }

	    if (is_enum)
	    {
		// "abstract" not supported in an enum
		emsg(_(e_abstract_cannot_be_used_in_enum));
		break;
	    }

	    if (is_interface)
	    {
		// "abstract" not supported in an interface
		emsg(_(e_abstract_cannot_be_used_in_interface));
		break;
	    }

	    if (!is_abstract)
	    {
		semsg(_(e_abstract_method_in_concrete_class), pa);
		break;
	    }

	    if (STRNCMP(p, "def", 3) != 0)
	    {
		emsg(_(e_abstract_must_be_followed_by_def));
		break;
	    }

	    abstract_method = TRUE;
	}

	int has_static = FALSE;
	char_u *ps = p;
	if (checkforcmd(&p, "static", 4))
	{
	    if (STRNCMP(ps, "static", 6) != 0)
	    {
		semsg(_(e_command_cannot_be_shortened_str), ps);
		break;
	    }

	    if (is_interface)
	    {
		emsg(_(e_static_member_not_supported_in_interface));
		break;
	    }
	    has_static = TRUE;

	    if (STRNCMP(p, "var", 3) != 0 && STRNCMP(p, "def", 3) != 0
		&& STRNCMP(p, "final", 5) != 0 && STRNCMP(p, "const", 5) != 0)
	    {
		emsg(_(e_static_must_be_followed_by_var_def_final_or_const));
		break;
	    }
	}

	int has_final = FALSE;
	int has_var = FALSE;
	int has_const = FALSE;
	if (checkforcmd(&p, "var", 3))
	    has_var = TRUE;
	else if (checkforcmd(&p, "final", 5))
	{
	    if (is_interface)
	    {
		emsg(_(e_final_variable_not_supported_in_interface));
		break;
	    }
	    has_final = TRUE;
	}
	else if (checkforcmd(&p, "const", 5))
	{
	    if (is_interface)
	    {
		emsg(_(e_const_variable_not_supported_in_interface));
		break;
	    }
	    has_const = TRUE;
	}

	// object members (public, read access, private):
	//	"var _varname"
	//	"var varname"
	//	"public var varname"
	//	"final _varname"
	//	"final varname"
	//	"public final varname"
	//	"const _varname"
	//	"const varname"
	//	"public const varname"
	// class members (public, read access, private):
	//	"static var _varname"
	//	"static var varname"
	//	"public static var varname"
	//	"static final _varname"
	//	"static final varname"
	//	"public static final varname"
	//	"static const _varname"
	//	"static const varname"
	//	"public static const varname"
	if (has_var || has_final || has_const)
	{
	    char_u *varname = p;
	    char_u *varname_end = NULL;
	    type_T *type = NULL;
	    char_u *init_expr = NULL;
	    int	    has_type = FALSE;

	    if (!eval_isnamec1(*p))
	    {
		if (has_static)
		    semsg(_(e_invalid_class_variable_declaration_str), line);
		else
		    semsg(_(e_invalid_object_variable_declaration_str), line);
		break;
	    }

	    if (is_interface && *varname == '_')
	    {
		// private variables are not supported in an interface
		semsg(_(e_protected_variable_not_supported_in_interface),
			varname);
		break;
	    }

	    if (parse_member(eap, line, varname, has_public,
			  &varname_end, &has_type, &type_list, &type,
			  !is_interface ? &init_expr: NULL) == FAIL)
		break;

	    if (is_reserved_varname(varname, varname_end)
		    || is_duplicate_variable(&classmembers, &objmembers,
							varname, varname_end))
	    {
		vim_free(init_expr);
		break;
	    }
	    if (add_member(has_static ? &classmembers : &objmembers, varname,
				varname_end, has_public, has_final, has_const,
				has_type, type, init_expr) == FAIL)
	    {
		vim_free(init_expr);
		break;
	    }
	}

	// constructors:
	//	  def new()
	//	  enddef
	//	  def newOther()
	//	  enddef
	// object methods and class functions:
	//	  def SomeMethod()
	//	  enddef
	//	  static def ClassFunction()
	//	  enddef
	//	  def someMethod<typeA, typeB>()
	//	  enddef
	else if (checkforcmd(&p, "def", 3))
	{
	    exarg_T	ea;
	    garray_T	lines_to_free;
	    int		is_new = STRNCMP(p, "new", 3) == 0
						|| STRNCMP(p, "_new", 4) == 0;

	    if (has_public)
	    {
		// "public" keyword is not supported when defining an object or
		// class method
		emsg(_(e_public_keyword_not_supported_for_method));
		break;
	    }

	    if (*p == NUL)
	    {
		// No method name following def
		semsg(_(e_not_valid_command_in_class_str), line);
		break;
	    }

	    if (is_interface && *p == '_')
	    {
		// private methods are not supported in an interface
		semsg(_(e_protected_method_not_supported_in_interface), p);
		break;
	    }

	    if (has_static && !is_new && SAFE_islower(*p) &&
					is_valid_builtin_obj_methodname(p))
	    {
		semsg(_(e_builtin_class_method_not_supported), p);
		break;
	    }

	    CLEAR_FIELD(ea);
	    ea.cmd = line;
	    ea.arg = p;
	    ea.cmdidx = CMD_def;
	    ea.ea_getline = eap->ea_getline;
	    ea.cookie = eap->cookie;

	    ga_init2(&lines_to_free, sizeof(char_u *), 50);
	    int class_flags;
	    if (is_interface)
		class_flags = CF_INTERFACE;
	    else
		class_flags = abstract_method ? CF_ABSTRACT_METHOD : CF_CLASS;
	    ufunc_T *uf = define_function(&ea, NULL, &lines_to_free,
			class_flags, objmembers.ga_data, objmembers.ga_len,
			NULL);
	    ga_clear_strings(&lines_to_free);

	    if (uf != NULL)
	    {
		if (is_new && !is_valid_constructor(uf, is_abstract,
								has_static))
		{
		    // private variables are not supported in an interface
		    semsg(_(e_protected_method_not_supported_in_interface),
			    uf->uf_name);
		    func_clear_free(uf, FALSE);
		    break;
		}

		// check for builtin method
		if (!is_new && SAFE_islower(*uf->uf_name) &&
					!object_check_builtin_method_sig(uf))
		{
		    func_clear_free(uf, FALSE);
		    break;
		}

		// Check the uf_name isn't used already.
		if (is_duplicate_method(&classfunctions, &objmethods, uf->uf_name))
		{
		    success = FALSE;
		    func_clear_free(uf, FALSE);
		    break;
		}

		garray_T *fgap = has_static || is_new
					       ? &classfunctions : &objmethods;
		if (ga_grow(fgap, 1) == FAIL)
		{
		    func_clear_free(uf, FALSE);
		    break;
		}
		{
		    if (is_new)
			uf->uf_flags |= FC_NEW;

		    if (abstract_method)
			uf->uf_flags |= FC_ABSTRACT;

		    ((ufunc_T **)fgap->ga_data)[fgap->ga_len] = uf;
		    ++fgap->ga_len;
		}
	    }
	}

	else
	{
	    if (is_class)
		semsg(_(e_not_valid_command_in_class_str), line);
	    else if (is_enum)
		semsg(_(e_not_valid_command_in_enum_str), line);
	    else
		semsg(_(e_not_valid_command_in_interface_str), line);
	    break;
	}
    }

    if (theline == NULL && !success)
    {
	if (is_class)
	    emsg(_(e_missing_endclass));
	else if (is_enum)
	    emsg(_(e_missing_endenum));
	else
	    emsg(_(e_missing_endinterface));
    }

    vim_free(theline);

    if (success && is_enum && (num_enum_values == 0 || !added_enum_values))
	// Empty enum statement. Add an empty "values" class variable
	success = enum_add_values_member(cl, &classmembers, num_enum_values,
								&type_list);

    /*
     * Check a few things
     */

    // Check the "extends" class is valid.
    if (success && extends != NULL)
	success = validate_extends_class(cl, extends, &extends_cl, is_class);
    VIM_CLEAR(extends);

    // Check the new object methods to make sure their access (public or
    // private) is the same as that in the extended class lineage.
    if (success && extends_cl != NULL)
	success = validate_extends_methods(&objmethods, extends_cl);

    // Check the new class and object variables are not duplicates of the
    // variables in the extended class lineage.  If an interface is extending
    // another interface, then it can duplicate the member variables.
    if (success && extends_cl != NULL)
    {
	if (is_class)
	    success = extends_check_dup_members(&objmembers, extends_cl);
	else
	    success = extends_check_intf_var_type(&objmembers, extends_cl);
    }

    // When extending an abstract class, make sure all the abstract methods in
    // the parent class are implemented.  If the current class is an abstract
    // class, then there is no need for this check.
    if (success && !is_abstract && extends_cl != NULL
				&& (extends_cl->class_flags & CLASS_ABSTRACT))
	success = validate_abstract_class_methods(&classfunctions,
						&objmethods, extends_cl);

    // Process the "implements" entries
    // Check all "implements" entries are valid.
    garray_T  intf_classes_ga;

    ga_init2(&intf_classes_ga, sizeof(class_T *), 5);

    if (success && ga_impl.ga_len > 0)
	success = validate_implements_classes(cl, &ga_impl, &intf_classes_ga,
					&objmethods, &objmembers, extends_cl);

    // inherit the super class interfaces
    if (success && extends_cl != NULL)
	success = add_super_class_interfaces(extends_cl, &ga_impl,
							&intf_classes_ga);

    // When validating failed "intf_classes" may have fewer items than
    // "ga_impl".
    intf_classes = intf_classes_ga.ga_data;
    intf_count = intf_classes_ga.ga_len;
    intf_classes_ga.ga_len = 0;

    // Check no function argument name is used as a class member.
    if (success)
	success = check_func_arg_names(&classfunctions, &objmethods,
							&classmembers);

    if (success)
    {
	// "endclass" or "endinterface" or "endenum" encountered without any
	// failures

	if (extends_cl != NULL)
	{
	    // The reference to "extends_cl" is moved to "cl".
	    cl->class_extends = extends_cl;
	    extends_cl_moved = TRUE;
	    set_class_extended(extends_cl);
	}

	// Add class and object variables to "cl".
	if (add_members_to_class(&classmembers,
				 NULL,
				 0,
				 &cl->class_class_members,
				 &cl->class_class_member_count) == FAIL
		|| add_members_to_class(&objmembers,
				 extends_cl == NULL ? NULL
					       : extends_cl->class_obj_members,
				 extends_cl == NULL ? 0
					  : extends_cl->class_obj_member_count,
				 &cl->class_obj_members,
				 &cl->class_obj_member_count) == FAIL)
	    goto cleanup;

	if (ga_impl.ga_len > 0)
	{
	    // Move the "implements" names into the class.
	    cl->class_interfaces = ALLOC_MULT(char_u *, ga_impl.ga_len);
	    if (cl->class_interfaces == NULL)
		goto cleanup;
	    cl->class_interface_count = ga_impl.ga_len;
	    for (int i = 0; i < ga_impl.ga_len; ++i)
		cl->class_interfaces[i] = ((char_u **)ga_impl.ga_data)[i];
	    VIM_CLEAR(ga_impl.ga_data);
	    ga_impl.ga_len = 0;

	    cl->class_interfaces_cl = intf_classes;
	    intf_classes = NULL;
	}
	else
	{
	    // The arrays may have been allocated without adding an item.
	    ga_clear(&ga_impl);
	    VIM_CLEAR(intf_classes);
	}

	if (cl->class_interface_count > 0 || extends_cl != NULL)
	{
	    // Add a method and member lookup table to each of the interface
	    // classes.
	    if (add_lookup_tables(cl, extends_cl, &objmethods) == FAIL)
		goto cleanup;
	}

	int	have_new = FALSE;
	ufunc_T	*class_func = NULL;
	for (int i = 0; i < classfunctions.ga_len; ++i)
	{
	    class_func = ((ufunc_T **)classfunctions.ga_data)[i];
	    if (STRCMP(class_func->uf_name, "new") == 0
				|| STRCMP(class_func->uf_name, "_new") == 0)
	    {
		have_new = TRUE;
		break;
	    }
	}

	if (have_new)
	    // The return type of new() is an object of class "cl"
	    class_func->uf_ret_type->tt_class = cl;
	else if ((is_class || is_enum) && !is_abstract && !have_new
		&& add_default_constructor(cl, &classfunctions,
							&type_list) == FAIL)
	    // No new() method was defined, adding the default constructor
	    // failed.
	    goto cleanup;

	// Move all the functions into the created class.
	if (add_classfuncs_objmethods(cl, extends_cl, &classfunctions,
							&objmethods) == FAIL)
	    goto cleanup;

	update_builtin_method_index(cl);

	cl->class_flags &= ~CLASS_INCOMPLETE;
	class_created(cl);

	// Allocate a typval for each class member and initialize it.  Keep a
	// reference meanwhile: an initializer may drop the one from the script
	// variable, e.g. by sourcing the script again.
	++cl->class_refcount;
	if ((is_class || is_enum) && cl->class_class_member_count > 0)
	    // On failure the class is still defined, continue below.
	    (void)add_class_members(cl, eap, &type_list);

	cl->class_type_list = type_list;

	if (is_enum)
	{
	    // clear the constructor method names, so that an enum class cannot
	    // be instantiated, also when initializing the enum values failed
	    enum_clear_constructors(cl);
	}
	class_unref(cl);

	// TODO:
	// - Fill hashtab with object members and methods ?

	restore_type_resolve_ctx(&save_trctx);

	return;
    }

cleanup:
    vim_free(extends);
    // When moved to "cl", the reference is dropped when "cl" is freed.
    if (extends_cl_moved)
	extends_cl = NULL;
    if (cl != NULL && IS_GENERIC_CLASS(cl))
	generic_class_remove_parents(cl, extends_cl, intf_classes,
				    intf_classes == NULL ? 0 : intf_count);
    class_unref(extends_cl);

    if (intf_classes != NULL)
    {
	for (int i = 0; i < intf_count; ++i)
	    class_unref(intf_classes[i]);
	vim_free(intf_classes);
    }
    ga_clear_strings(&ga_impl);

    for (int round = 1; round <= 2; ++round)
    {
	garray_T *gap = round == 1 ? &classmembers : &objmembers;
	if (gap->ga_data == NULL)
	    continue;

	for (int i = 0; i < gap->ga_len; ++i)
	{
	    ocmember_T *m = ((ocmember_T *)gap->ga_data) + i;
	    VIM_CLEAR_STRING(m->ocm_name);
	    vim_free(m->ocm_init);
	}
	ga_clear(gap);
    }

    // The functions were moved into "cl" when "ga_data" is NULL.
    for (int i = 0; objmethods.ga_data != NULL && i < objmethods.ga_len; ++i)
    {
	ufunc_T *uf = ((ufunc_T **)objmethods.ga_data)[i];
	func_clear_free(uf, FALSE);
    }
    ga_clear(&objmethods);

    for (int i = 0; classfunctions.ga_data != NULL
					  && i < classfunctions.ga_len; ++i)
    {
	ufunc_T *uf = ((ufunc_T **)classfunctions.ga_data)[i];
	func_clear_free(uf, FALSE);
    }
    ga_clear(&classfunctions);

    clear_type_list(&type_list);

    generic_args_table_clear(&gatab);

    restore_type_resolve_ctx(&save_trctx);
}

/*
 * Find member "name" in class "cl", set "member_idx" to the member index and
 * return its type.
 * When "is_object" is TRUE, then look for object members.  Otherwise look for
 * class members.
 * When not found "member_idx" is set to -1 and t_any is returned.
 * Set *p_m ocmmember_T if not NULL
 */
    type_T *
oc_member_type(
    class_T	*cl,
    int		is_object,
    char_u	*name,
    char_u	*name_end,
    int		*member_idx)
{
    size_t	len = name_end - name;
    ocmember_T	*m;

    *member_idx = -1;  // not found (yet)

    m = member_lookup(cl, is_object ? VAR_OBJECT : VAR_CLASS, name, len,
								member_idx);
    if (m == NULL)
    {
	member_not_found_msg(cl, is_object ? VAR_OBJECT : VAR_CLASS, name,
									len);
	return &t_any;
    }

    return m->ocm_type;
}

/*
 * Given a class or object variable index, return the variable type
 */
    type_T *
oc_member_type_by_idx(
    class_T	*cl,
    int		is_object,
    int		member_idx)
{
    ocmember_T	*m;
    int		member_count;

    if (is_object)
    {
	m = cl->class_obj_members;
	member_count = cl->class_obj_member_count;
    }
    else
    {
	m = cl->class_class_members;
	member_count = cl->class_class_member_count;
    }

    if (member_idx >= member_count)
	return NULL;

    return m[member_idx].ocm_type;
}

/*
 * Type aliases (:type)
 */

    static void
typealias_free(typealias_T *ta)
{
    // ta->ta_type is freed in clear_type_list()
    vim_free(ta->ta_name);
    vim_free(ta);
}

    void
typealias_unref(typealias_T *ta)
{
    if (ta != NULL && --ta->ta_refcount <= 0)
	typealias_free(ta);
}

/*
 * Handle ":type".  Create an alias for a type specification.
 */
    void
ex_type(exarg_T *eap)
{
    char_u	*arg = eap->arg;

    if (!current_script_is_vim9()
		|| (cmdmod.cmod_flags & CMOD_LEGACY)
		|| !getline_equal(eap->ea_getline, eap->cookie, getsourceline))
    {
	emsg(_(e_type_can_only_be_defined_in_vim9_script));
	return;
    }

    if (*arg == NUL)
    {
	emsg(_(e_missing_typealias_name));
	return;
    }

    if (!ASCII_ISUPPER(*arg))
    {
	semsg(_(e_type_name_must_start_with_uppercase_letter_str), arg);
	return;
    }

    char_u *name_end = find_name_end(arg, NULL, NULL, FNE_CHECK_START);
    if (!IS_WHITE_OR_NUL(*name_end))
    {
	semsg(_(e_white_space_required_after_name_str), arg);
	return;
    }
    char_u *name_start = arg;

    arg = skipwhite(name_end);
    if (*arg != '=')
    {
	semsg(_(e_missing_equal_str), arg);
	return;
    }
    if (!IS_WHITE_OR_NUL(*(arg + 1)))
    {
	semsg(_(e_white_space_required_after_str_str), "=", arg);
	return;
    }
    arg++;
    arg = skipwhite(arg);

    if (*arg == NUL)
    {
	emsg(_(e_missing_typealias_type));
	return;
    }

    scriptitem_T    *si = SCRIPT_ITEM(current_sctx.sc_sid);
    type_T *type = parse_type(&arg, &si->sn_type_list, NULL, TRUE);
    if (type == NULL)
	return;

    if (*arg != NUL)
    {
	// some text after the type
	semsg(_(e_trailing_characters_str), arg);
	return;
    }

    int cc = *name_end;
    *name_end = NUL;

    typval_T tv;
    tv.v_type = VAR_UNKNOWN;
    if (eval_variable_import(name_start, &tv, EVAL_VAR_NO_GENERIC) == OK)
    {
	dictitem_T  *di = find_var(name_start, NULL, TRUE);
	int	    is_typealias = tv.v_type == VAR_TYPEALIAS;

	clear_tv(&tv);
	// When sourcing a "noclear" script again the item can be redefined,
	// set_var_const() takes care of that.
	if (di == NULL || (di->di_flags & DI_FLAGS_RELOAD) == 0)
	{
	    if (is_typealias)
		semsg(_(e_typealias_already_exists_for_str), name_start);
	    else
		semsg(_(e_redefining_script_item_str), name_start);
	    goto done;
	}
    }

    // Create a script-local variable for the type alias.  "object<any>" has
    // no class, it is handled like other types.
    if (type->tt_type != VAR_OBJECT || type->tt_class == NULL)
    {
	tv.v_type = VAR_TYPEALIAS;
	tv.v_lock = 0;
	tv.vval.v_typealias = ALLOC_CLEAR_ONE(typealias_T);
	if (tv.vval.v_typealias == NULL)
	    goto done;
	++tv.vval.v_typealias->ta_refcount;
	tv.vval.v_typealias->ta_name = vim_strsave(name_start);
	if (tv.vval.v_typealias->ta_name == NULL)
	{
	    vim_free(tv.vval.v_typealias);
	    goto done;
	}
	tv.vval.v_typealias->ta_type = type;
	tv.vval.v_typealias->ta_depth = parse_type_depth();
    }
    else
    {
	// When creating a type alias for a class, use the class type itself to
	// create the type alias variable.  This is needed to use the type
	// alias to invoke class methods (e.g. new()) and use class variables.
	tv.v_type = VAR_CLASS;
	tv.v_lock = 0;
	tv.vval.v_class = type->tt_class;
	++tv.vval.v_class->class_refcount;
    }
    set_var_const(name_start, current_sctx.sc_sid, NULL, &tv, FALSE,
						ASSIGN_CONST | ASSIGN_FINAL, 0);

done:
    *name_end = cc;
}

/*
 * Returns OK if a member variable named "name" is present in the class "cl".
 * Otherwise returns FAIL.  If found, the member variable typval is set in
 * "rettv".  If "is_object" is TRUE, then the object member variable table is
 * searched.  Otherwise the class member variable table is searched.
 */
    int
get_member_tv(
    class_T	*cl,
    int		is_object,
    char_u	*name,
    size_t	namelen,
    class_T	*current_class,
    typval_T	*rettv)
{
    ocmember_T *m;
    int		m_idx;

    m = member_lookup(cl, is_object ? VAR_OBJECT : VAR_CLASS, name, namelen,
								&m_idx);
    if (m == NULL)
	return FAIL;

    if (*name == '_' && (current_class == NULL ||
				!class_instance_of(current_class, cl)))
    {
	emsg_var_cl_define(e_cannot_access_protected_variable_str,
							m->ocm_name.string, 0, cl);
	return FAIL;
    }

    if (is_object)
    {
	// The object only contains a pointer to the class, the member values
	// array follows right after that.
	object_T *obj = rettv->vval.v_object;
	typval_T *tv = (typval_T *)(obj + 1) + m_idx;
	copy_tv(tv, rettv);
	set_tv_type(rettv, m->ocm_type);
	object_unref(obj);
    }
    else
    {
	if (cl->class_members_tv[m_idx].v_type == VAR_UNKNOWN)
	{
	    // used by the initializer of an earlier class variable
	    semsg(_(e_class_variable_str_used_before_initialized),
							   m->ocm_name.string);
	    return FAIL;
	}
	copy_tv(&cl->class_members_tv[m_idx], rettv);
	set_tv_type(rettv, m->ocm_type);
	class_unref(cl);
    }

    return OK;
}

/*
 * Call an object or class method "name" in class "cl".  The method return
 * value is returned in "rettv".
 */
    static int
call_oc_method(
    class_T	*cl,
    char_u	*name,
    size_t	len,
    char_u	*name_end,
    evalarg_T	*evalarg,
    char_u	**arg,
    generic_args_tab_T	*gatab,	// generic types
    typval_T	*rettv)
{
    ufunc_T	*fp;
    typval_T	argvars[MAX_FUNC_ARGS + 1];
    int		argcount = 0;
    ocmember_T	*ocm = NULL;
    int		m_idx;

    fp = method_lookup(cl, rettv->v_type, name, len, NULL);
    if (fp == NULL)
    {
	// could be an object or class funcref variable
	ocm = member_lookup(cl, rettv->v_type, name, len, &m_idx);
	if (ocm == NULL || ocm->ocm_type->tt_type != VAR_FUNC)
	{
	    method_not_found_msg(cl, rettv->v_type, name, len);
	    return FAIL;
	}

	if (*name == '_')
	{
	    // Protected object or class funcref variable
	    semsg(_(e_cannot_access_protected_variable_str), ocm->ocm_name.string,
		    cl->class_name.string);
	    return FAIL;
	}

	if (rettv->v_type == VAR_OBJECT)
	{
	    // funcref object variable
	    object_T	*obj = rettv->vval.v_object;
	    typval_T	*tv = (typval_T *)(obj + 1) + m_idx;
	    copy_tv(tv, rettv);
	}
	else
	    // funcref class variable
	    copy_tv(&cl->class_members_tv[m_idx], rettv);
	*arg = name_end;
	return OK;
    }

    if (ocm == NULL && *fp->uf_name == '_')
    {
	// Cannot access a protected method outside of a class
	semsg(_(e_cannot_access_protected_method_str), fp->uf_name);
	return FAIL;
    }

    // process generic function call
    if (fp != NULL)
    {
	fp = generic_func_get(fp, gatab);
	if (fp == NULL)
	    return FAIL;
    }

    char_u *argp = name_end;
    int ret = get_func_arguments(&argp, evalarg, 0, argvars, &argcount, FALSE);
    if (ret == FAIL)
    {
	while (--argcount >= 0)
	    clear_tv(&argvars[argcount]);
	return FAIL;
    }

    funcexe_T funcexe;
    CLEAR_FIELD(funcexe);
    funcexe.fe_evaluate = TRUE;
    if (rettv->v_type == VAR_OBJECT)
    {
	funcexe.fe_object = rettv->vval.v_object;
	++funcexe.fe_object->obj_refcount;
    }
    if (evalarg != NULL)
	funcexe.fe_cctx = evalarg->eval_cctx;

    // Clear the class or object after calling the function, in
    // case the refcount is one.
    typval_T tv_tofree = *rettv;
    rettv->v_type = VAR_UNKNOWN;

    // Call the user function.  Result goes into rettv;
    int error = call_user_func_check(fp, argcount, argvars, rettv, &funcexe,
								NULL);

    // Clear the previous rettv and the arguments.
    clear_tv(&tv_tofree);
    for (int idx = 0; idx < argcount; ++idx)
	clear_tv(&argvars[idx]);

    if (error != FCERR_NONE)
    {
	user_func_error(error, printable_func_name(fp), funcexe.fe_found_var);
	return FAIL;
    }
    *arg = argp;

    return OK;
}

/*
 * Create a partial typval for "obj.obj_method" and store it in "rettv".
 * Returns OK on success and FAIL on memory allocation failure.
 */
    int
obj_method_to_partial_tv(object_T *obj, ufunc_T *obj_method, typval_T *rettv)
{
    partial_T *pt = ALLOC_CLEAR_ONE(partial_T);
    if (pt == NULL)
	return FAIL;

    pt->pt_refcount = 1;
    if (obj != NULL)
    {
	pt->pt_obj = obj;
	++pt->pt_obj->obj_refcount;
    }
    pt->pt_auto = TRUE;
    pt->pt_func = obj_method;
    func_ptr_ref(pt->pt_func);

    rettv->v_type = VAR_PARTIAL;
    rettv->vval.v_partial = pt;

    return OK;
}

/*
 * Evaluate what comes after a class:
 * - class member: SomeClass.varname
 * - class function: SomeClass.SomeMethod()
 * - class constructor: SomeClass.new()
 * - object member: someObject.varname
 * - object method: someObject.SomeMethod()
 *
 * "*arg" points to the '.'.
 * "*arg" is advanced to after the member name or method call.
 *
 * Returns FAIL or OK.
 */
    int
class_object_index(
    char_u	**arg,
    typval_T	*rettv,
    evalarg_T	*evalarg,
    int		verbose UNUSED)	// give error messages
{
    int	ret = FAIL;

    if (VIM_ISWHITE((*arg)[1]))
    {
	semsg(_(e_no_white_space_allowed_after_str_str), ".", *arg);
	return FAIL;
    }

    ++*arg;
    char_u *name = *arg;
    char_u *name_end = find_name_end(name, NULL, NULL, FNE_CHECK_START);
    if (name_end == name)
	return FAIL;
    size_t len = name_end - name;

    int did_emsg_save = did_emsg;
    class_T *cl;
    if (rettv->v_type == VAR_CLASS)
	cl = rettv->vval.v_class;
    else // VAR_OBJECT
    {
	if (rettv->vval.v_object == NULL)
	{
	    emsg(_(e_using_null_object));
	    return FAIL;
	}
	cl = rettv->vval.v_object->obj_class;
    }

    if (cl == NULL)
    {
	emsg(_(e_incomplete_type));
	return FAIL;
    }

    generic_args_tab_T	gatab;

    generic_args_table_init(&gatab);

    if (*name_end == '<')
    {
	cctx_T	    *cctx = NULL;

	if (evalarg != NULL)
	    cctx = evalarg->eval_cctx;

	// calling a generic method
	name_end = parse_generic_type_args(name, len, name + len, &gatab,
									cctx);
	if (name_end == NULL)
	    goto done;
    }

    if (*name_end == '(')
	// Invoke the class or object method
	ret = call_oc_method(cl, name, len, name_end, evalarg, arg,
							&gatab, rettv);
    else if (rettv->v_type == VAR_OBJECT || rettv->v_type == VAR_CLASS)
    {
	// Search in the object member variable table and the class member
	// variable table.
	int is_object = rettv->v_type == VAR_OBJECT;
	if (get_member_tv(cl, is_object, name, len, NULL, rettv) == OK)
	{
	    *arg = name_end;
	    ret = OK;
	    goto done;
	}

	// could be a class method or an object method
	int	fidx;
	ufunc_T	*fp = method_lookup(cl, rettv->v_type, name, len, &fidx);
	if (fp != NULL)
	{
	    // Protected methods are not accessible outside the class
	    if (fp->uf_defclass != evalarg->eval_class
		    && *name == '_')
	    {
		semsg(_(e_cannot_access_protected_method_str), fp->uf_name);
		goto done;
	    }

	    if (obj_method_to_partial_tv(is_object ? rettv->vval.v_object :
						NULL, fp, rettv) == FAIL)
		goto done;

	    *arg = name_end;
	    ret = OK;
	    goto done;
	}

	if (did_emsg == did_emsg_save)
	    member_not_found_msg(cl, rettv->v_type, name, len);
    }

done:
    generic_args_table_clear(&gatab);

    return ret;
}

/*
 * If "arg" points to a class or object method, return it.  Also handles
 * "import.Class.Method" and "GenericClass<type>.Method".
 * Otherwise return NULL, possibly after giving an error message.
 */
    ufunc_T *
find_class_func(char_u **arg)
{
    char_u *name = *arg;
    char_u *name_end = find_name_end(name, NULL, NULL, FNE_CHECK_START);
    if (name_end == name || (*name_end != '.' && *name_end != '<'))
	return NULL;

    ufunc_T	*fp = NULL;
    typval_T	tv;
    tv.v_type = VAR_UNKNOWN;
    // Only a class, an object or an import, not a function.
    if (eval_variable(name, (int)(name_end - name), 0, &tv, NULL,
		EVAL_VAR_NOAUTOLOAD | EVAL_VAR_IMPORT | EVAL_VAR_NO_GENERIC
					    | EVAL_VAR_NO_FUNC) == FAIL)
	return NULL;

    if (tv.v_type == VAR_ANY && *name_end == '.')
    {
	// "import.ClassName"
	int sid = tv.vval.v_number;

	name = name_end + 1;
	name_end = find_name_end(name, NULL, NULL, FNE_CHECK_START);
	if (name_end == name || eval_variable(name, (int)(name_end - name),
		      sid, &tv, NULL, EVAL_VAR_NOAUTOLOAD | EVAL_VAR_NO_GENERIC
					    | EVAL_VAR_NO_FUNC) == FAIL)
	    return NULL;
    }
    if (tv.v_type != VAR_CLASS && tv.v_type != VAR_OBJECT)
	goto fail_after_eval;

    class_T *cl = tv.v_type == VAR_CLASS ? tv.vval.v_class
						 : tv.vval.v_object->obj_class;
    if (cl == NULL)
	goto fail_after_eval;
    if (tv.v_type == VAR_CLASS)
    {
	// "GenericClass<type>": use the class with the specified types.  Gives
	// an error for missing types or types for a class that is not generic.
	cl = eval_generic_class(cl, &name_end, NULL);
	if (cl == NULL)
	    goto fail_after_eval;
    }
    if (*name_end != '.')
	goto fail_after_eval;
    size_t len;
    char_u *fname = name_end + 1;
    char_u *fname_end = find_name_end(fname, NULL, NULL, FNE_CHECK_START);
    if (fname_end == fname)
	goto fail_after_eval;
    len = fname_end - fname;

    fp = method_lookup(cl, tv.v_type, fname, len, NULL);

    if (fp != NULL)
    {
	fp = eval_generic_func(fp, fname, &fname_end);
	if (fp != NULL)
	    *arg = fname_end;
    }

fail_after_eval:
    clear_tv(&tv);
    return fp;
}

/*
 * Returns the index of class variable "name" in the class "cl".
 * Returns -1, if the variable is not found.
 * If "namelen" is zero, then it is assumed that "name" is NUL terminated.
 */
    int
class_member_idx(class_T *cl, char_u *name, size_t namelen)
{
    int idx;
    class_member_lookup(cl, name, namelen, &idx);
    return idx;
}

/*
 * Returns a pointer to the class member variable "name" in the class "cl".
 * Returns NULL if the variable is not found.
 * The member variable index is set in "idx".
 */
    ocmember_T *
class_member_lookup(class_T *cl, char_u *name, size_t namelen, int *idx)
{
    ocmember_T	*ret_m = NULL;
    int		ret_idx = -1;
    for (int i = 0; i < cl->class_class_member_count; ++i)
    {
	ocmember_T *m = &cl->class_class_members[i];
	if (namelen)
	{
	    if (namelen == m->ocm_name.length
		&& STRNCMP(name, m->ocm_name.string, namelen) == 0)
	    {
		ret_m = m;
		ret_idx = i;
		break;
	    }
	}
	else if (STRCMP(name, m->ocm_name.string) == 0)
	{
	    ret_m = m;
	    ret_idx = i;
	    break;
	}
    }
    if (idx != NULL)
	*idx = ret_idx;
    return ret_m;
}

/*
 * Returns a pointer to the class method "name" in class "cl".
 * Returns NULL if the method is not found.
 * The method index is set in "idx".
 */
    static ufunc_T *
class_method_lookup(class_T *cl, char_u *name, size_t namelen, int *idx)
{
    ufunc_T	*ret_fp = NULL;
    int		ret_idx = -1;
    for (int i = 0; i < cl->class_class_function_count; ++i)
    {
	ufunc_T *fp = cl->class_class_functions[i];
	char_u *ufname = (char_u *)fp->uf_name;
	if (STRNCMP(name, ufname, namelen) == 0 && ufname[namelen] == NUL)
	{
	    ret_fp = fp;
	    ret_idx = i;
	    break;
	}
    }
    if (idx != NULL)
	*idx = ret_idx;
    return ret_fp;
}

/*
 * Returns the index of class method "name" in the class "cl".
 * Returns -1, if the method is not found.
 */
    int
class_method_idx(class_T *cl, char_u *name, size_t namelen)
{
    int idx;
    class_method_lookup(cl, name, namelen, &idx);
    return idx;
}

/*
 * Returns the index of object member variable "name" in the class "cl".
 * Returns -1, if the variable is not found.
 * If "namelen" is zero, then it is assumed that "name" is NUL terminated.
 */
    static int
object_member_idx(class_T *cl, char_u *name, size_t namelen)
{
    int idx;
    object_member_lookup(cl, name, namelen, &idx);
    return idx;
}

/*
 * Returns a pointer to the object member variable "name" in the class "cl".
 * Returns NULL if the variable is not found.
 * The object member variable index is set in "idx".
 */
    ocmember_T *
object_member_lookup(class_T *cl, char_u *name, size_t namelen, int *idx)
{
    ocmember_T	*ret_m = NULL;
    int		ret_idx = -1;
    for (int i = 0; i < cl->class_obj_member_count; ++i)
    {
	ocmember_T  *m = &cl->class_obj_members[i];
	if (namelen)
	{
	    if (namelen == m->ocm_name.length
		&& STRNCMP(name, m->ocm_name.string, namelen) == 0)
	    {
		ret_m = m;
		ret_idx = i;
		break;
	    }
	}
	else if (STRCMP(name, m->ocm_name.string) == 0)
	{
	    ret_m = m;
	    ret_idx = i;
	    break;
	}
    }
    if (idx != NULL)
	*idx = ret_idx;
    return ret_m;
}

/*
 * Returns a pointer to the object method "name" in class "cl".
 * Returns NULL if the method is not found.
 * The object method index is set in "idx".
 */
    static ufunc_T *
object_method_lookup(class_T *cl, char_u *name, size_t namelen, int *idx)
{
    ufunc_T	*ret_fp = NULL;
    int		ret_idx = -1;
    for (int i = 0; i < cl->class_obj_method_count; ++i)
    {
	ufunc_T *fp = cl->class_obj_methods[i];
	// Use a separate pointer to avoid that ASAN complains about
	// uf_name[] only being 4 characters.
	char_u *ufname = (char_u *)fp->uf_name;
	if (STRNCMP(name, ufname, namelen) == 0 && ufname[namelen] == NUL)
	{
	    ret_fp = fp;
	    ret_idx = i;
	    break;
	}
    }
    if (idx != NULL)
	*idx = ret_idx;
    return ret_fp;
}

/*
 * Returns the index of object method "name" in the class "cl".
 * Returns -1, if the method is not found.
 */
    int
object_method_idx(class_T *cl, char_u *name, size_t namelen)
{
    int idx;
    object_method_lookup(cl, name, namelen, &idx);
    return idx;
}

/*
 * Lookup a class or object member variable by name.  If v_type is VAR_CLASS,
 * then lookup a class member variable and if it is VAR_OBJECT, then lookup a
 * object member variable.
 *
 * Returns a pointer to the member variable structure if variable is found.
 * Otherwise returns NULL.  The member variable index is set in "*idx".
 */
    ocmember_T *
member_lookup(
    class_T	*cl,
    vartype_T	v_type,
    char_u	*name,
    size_t	namelen,
    int		*idx)
{
    if (v_type == VAR_CLASS)
	return class_member_lookup(cl, name, namelen, idx);

    return object_member_lookup(cl, name, namelen, idx);
}

/*
 * Find the class that defines the named member. Look up the hierarchy
 * starting at "cl".
 *
 * Return the class that defines the member "name", else NULL.
 * Fill in "p_m", if specified, for ocmember_T in found class.
 */
// NOTE: if useful for something could also indirectly return vartype and idx.
    static class_T *
class_defining_member(class_T *cl, char_u *name, size_t len, ocmember_T **p_m)
{
    class_T	*cl_found = NULL;
    vartype_T	vartype = VAR_UNKNOWN;
    ocmember_T	*m_found = NULL;

    len = len != 0 ? len : STRLEN(name);

    // Loop assumes if member is not defined in "cl", then it is not
    // defined in any super class; the last class where it's found is the
    // class where it is defined. Once the vartype is found, the other
    // type is no longer checked.
    for (class_T *super = cl; super != NULL; super = super->class_extends)
    {
	class_T		*cl_tmp = NULL;
	ocmember_T	*m = NULL;
	if (vartype == VAR_UNKNOWN || vartype == VAR_OBJECT)
	{
	    if ((m = object_member_lookup(super, name, len, NULL)) != NULL)
	    {
		cl_tmp = super;
		vartype = VAR_OBJECT;
	    }
	}
	if (vartype == VAR_UNKNOWN || vartype == VAR_CLASS)
	{
	    if (( m = class_member_lookup(super, name, len, NULL)) != NULL)
	    {
		cl_tmp = super;
		vartype = VAR_CLASS;
	    }
	}
	if (cl_tmp == NULL)
	    break;  // member is not in this or any super class.
	cl_found = cl_tmp;
	m_found = m;
    }
    if (p_m != NULL)
	*p_m = m_found;
    return cl_found;
}

/*
 * Lookup a class or object method by name.  If v_type is VAR_CLASS, then
 * lookup a class method and if it is VAR_OBJECT, then lookup a object method.
 *
 * Returns a pointer to the method structure if variable is found.
 * Otherwise returns NULL.  The method variable index is set in "*idx".
 */
    ufunc_T *
method_lookup(
    class_T	*cl,
    vartype_T	v_type,
    char_u	*name,
    size_t	namelen,
    int		*idx)
{
    if (v_type == VAR_CLASS)
	return class_method_lookup(cl, name, namelen, idx);
    else
	return object_method_lookup(cl, name, namelen, idx);
}

/*
 * Return TRUE if current context "cctx_arg" is inside class "cl".
 * Return FALSE if not.
 */
    int
inside_class(cctx_T *cctx_arg, class_T *cl)
{
    for (cctx_T *cctx = cctx_arg; cctx != NULL; cctx = cctx->ctx_outer)
    {
	if (cctx->ctx_ufunc == NULL)
	    continue;
	if (class_instance_of(cctx->ctx_ufunc->uf_class, cl))
	    return TRUE;
	// Inside "Box<T>" also "Box<U>" can be accessed.
	for (class_T *clp = cctx->ctx_ufunc->uf_class; clp != NULL;
						    clp = clp->class_extends)
	    if (class_same_generic(clp, cl))
		return TRUE;
    }
    return FALSE;
}

/*
 * Return TRUE if "cl1" and "cl2" are the same class or are created from the
 * same generic class (e.g. "Box<number>" and "Box<string>").
 */
    int
class_same_generic(class_T *cl1, class_T *cl2)
{
    if (cl1 == cl2)
	return TRUE;
    if (cl1 == NULL || cl2 == NULL)
	return FALSE;

    class_T *g1 = cl1->class_generic_base != NULL
					    ? cl1->class_generic_base : cl1;
    class_T *g2 = cl2->class_generic_base != NULL
					    ? cl2->class_generic_base : cl2;
    return g1 == g2;
}

/*
 * Return TRUE if object/class variable "m" is read-only.
 * Also give an error message.
 */
    int
oc_var_check_ro(class_T *cl, ocmember_T *m)
{
    if (m->ocm_flags & (OCMFLAG_FINAL | OCMFLAG_CONST))
    {
	semsg(_(e_cannot_change_readonly_variable_str_in_class_str),
		m->ocm_name.string, cl->class_name.string);
	return TRUE;
    }
    return FALSE;
}

/*
 * Lock all the constant object variables.  Called after creating and
 * initializing a new object.
 */
    void
obj_lock_const_vars(object_T *obj)
{
    for (int i = 0; i < obj->obj_class->class_obj_member_count; i++)
    {
	ocmember_T *ocm = &obj->obj_class->class_obj_members[i];
	if (ocm->ocm_flags & OCMFLAG_CONST)
	{
	    typval_T *mtv = ((typval_T *)(obj + 1)) + i;
	    item_lock(mtv, DICT_MAXNEST, TRUE, TRUE);
	}
    }
}

/*
 * Create a new instance of class "cl"
 */
    object_T *
alloc_object(class_T *cl)
{
    object_T	*obj;
    int		sz;

    if (cl == NULL)
	return NULL;

    sz = sizeof(object_T) + cl->class_obj_member_count * sizeof(typval_T);
    obj = alloc_clear(sz);
    if (obj == NULL)
	return NULL;

    obj->obj_class = cl;
    ++cl->class_refcount;
    obj->obj_refcount = 1;
    object_created(obj);

    // When creating an enum value object, initialize the name and ordinal
    // object variables.
    if (IS_ENUM(cl))
	enum_set_internal_obj_vars(cl, obj);

    return obj;
}

/*
 * Make a copy of an object.
 */
    void
copy_object(typval_T *from, typval_T *to)
{
    if (from->vval.v_object == NULL)
	to->vval.v_object = NULL;
    else
    {
	to->vval.v_object = from->vval.v_object;
	++to->vval.v_object->obj_refcount;
    }
}

/*
 * Make a copy of a class.
 */
    void
copy_class(typval_T *from, typval_T *to)
{
    if (from->vval.v_class == NULL)
	to->vval.v_class = NULL;
    else
    {
	to->vval.v_class = from->vval.v_class;
	++to->vval.v_class->class_refcount;
    }
}

/*
 * Free the class "cl" and its contents.
 */
    static void
class_free(class_T *cl)
{
    // Freeing what the class contains may recursively come back here.
    // Clear "class_name" first, if it is NULL the class does not need to
    // be freed.
    VIM_CLEAR_STRING(cl->class_name);

    // A lambda defined in the class must not use it anymore.
    if (cl->class_flags & CLASS_LAMBDA_DEFCLASS)
	lambda_clear_defclass(cl);

    if (IS_GENERIC_CLASS(cl))
	generic_class_remove_parents(cl, cl->class_extends,
			cl->class_interfaces_cl, cl->class_interface_count);
    class_unref(cl->class_extends);

    for (int i = 0; i < cl->class_interface_count; ++i)
    {
	vim_free(((char_u **)cl->class_interfaces)[i]);
	if (cl->class_interfaces_cl[i] != NULL)
	    class_unref(cl->class_interfaces_cl[i]);
    }
    vim_free(cl->class_interfaces);
    vim_free(cl->class_interfaces_cl);

    itf2class_T *next;
    for (itf2class_T *i2c = cl->class_itf2class; i2c != NULL; i2c = next)
    {
	next = i2c->i2c_next;
	vim_free(i2c);
    }

    for (int i = 0; i < cl->class_class_member_count; ++i)
    {
	ocmember_T *m = &cl->class_class_members[i];
	VIM_CLEAR_STRING(m->ocm_name);
	vim_free(m->ocm_init);
	if (cl->class_members_tv != NULL)
	    clear_tv(&cl->class_members_tv[i]);
    }
    vim_free(cl->class_class_members);
    vim_free(cl->class_members_tv);

    for (int i = 0; i < cl->class_obj_member_count; ++i)
    {
	ocmember_T *m = &cl->class_obj_members[i];
	VIM_CLEAR_STRING(m->ocm_name);
	vim_free(m->ocm_init);
    }
    vim_free(cl->class_obj_members);

    for (int i = 0; i < cl->class_class_function_count; ++i)
    {
	ufunc_T *uf = cl->class_class_functions[i];
	// For an enum class, the constructor function names are cleared.  Set
	// the name back, so that clearing the function will work properly.
	if (IS_ENUM(cl) && IS_CONSTRUCTOR_METHOD(uf) && *uf->uf_name == NUL)
	    STRCPY(uf->uf_name, "new");
	func_clear_free(uf, FALSE);
    }
    vim_free(cl->class_class_functions);

    for (int i = 0; i < cl->class_obj_method_count; ++i)
    {
	ufunc_T *uf = cl->class_obj_methods[i];
	func_clear_free(uf, FALSE);
    }
    vim_free(cl->class_obj_methods);

    clear_type_list(&cl->class_type_list);

    generic_class_clear_items(cl);

    class_cleared(cl);

    vim_free(cl);
}

/*
 * Returns the number of references from the class members of class "cl" to cl"
 * itself.
 */
    static int
class_get_selfrefs(class_T *cl)
{
    int		self_refs = 0;
    typval_T	*tv;
    int		values_idx = -1;

    // When defining the class failed the values may not have been created.
    if (cl->class_members_tv == NULL)
	return 0;

    // The enum values before the "values" class variable are also
    // referenced from that List, but only when it was created.
    if (IS_ENUM(cl))
    {
	for (int i = 0; i < cl->class_class_member_count; ++i)
	{
	    if (cl->class_members_tv[i].v_type == VAR_LIST
		    && STRCMP(cl->class_class_members[i].ocm_name.string,
							      "values") == 0)
	    {
		values_idx = i;
		break;
	    }
	}
    }

    for (int i = 0; i < cl->class_class_member_count; ++i)
    {
	tv = &cl->class_members_tv[i];
	if (tv->v_type == VAR_OBJECT && tv->vval.v_object != NULL
		&& tv->vval.v_object->obj_class == cl
		&& tv->vval.v_object->obj_refcount == (i < values_idx ? 2 : 1))
	    self_refs++;
    }

    return self_refs;
}

/*
 * Returns TRUE if enum "cl" can be freed.  An enum can be freed, if the enum
 * values are no longer referenced and the "values" class member is also not
 * referenced.
 */
    static int
can_free_enum(class_T *cl)
{
    // When defining the enum failed the values may not have been created.
    if (cl->class_members_tv == NULL)
	return TRUE;
    for (int i = 0; i < cl->class_class_member_count; ++i)
    {
	typval_T	*tv = &cl->class_members_tv[i];
	ocmember_T	*ocm = &cl->class_class_members[i];

	if (tv->v_type != VAR_OBJECT && tv->v_type != VAR_LIST)
	    // In an enum, the first set of class members are the enum values.
	    // Followed by the "values" member which is a List of enum values.
	    // If all of those members are no longer referenced, then the enum
	    // may be freed.
	    return TRUE;

	if (tv->v_type == VAR_LIST
		&& tv->vval.v_list->lv_type->tt_member->tt_type == VAR_OBJECT
		&& tv->vval.v_list->lv_type->tt_member->tt_class == cl
		&& STRCMP(ocm->ocm_name.string, "values") == 0)
	{
	    // "values" class member is referenced outside
	    if (tv->vval.v_list->lv_refcount > 1)
		return FALSE;
	    break;
	}

	if (tv->vval.v_object->obj_refcount > 2)
	    // enum value is referenced outside
	    return FALSE;
    }

    return TRUE;
}

/*
 * Returns TRUE if class "cl" has no references outside of the references from
 * it's own class members and can be freed.  If it is an enum, then checks
 * whether the enum values and the "values" members are referenced elsewhere.
 */
    static int
can_free_class(class_T *cl)
{
    int		can_free = FALSE;
    int		self_refs = 0;

    if (IS_ENUM(cl) && !can_free_enum(cl))
	return FALSE;

    if (cl->class_refcount > 0)
	self_refs = class_get_selfrefs(cl);

    // If the class is no longer referenced or only referenced from it's own
    // class member, then it can be freed.
    if (cl->class_refcount <= 0 || cl->class_refcount == self_refs)
	can_free = TRUE;

    // The concrete classes of a generic class use the generic class and each
    // other in their types.  Keep them all while one of them is in use.
    if (can_free && IS_GENERIC_CLASS(cl) && generic_class_in_use(cl))
	can_free = FALSE;

    return can_free;
}

/*
 * Unreference a class.  Free it when the reference count goes down to zero.
 * When "cl" was created from a generic class that is no longer referenced,
 * the generic class may be freed too.
 */
    void
class_unref(class_T *cl)
{
    if (cl == NULL)
	return;

    --cl->class_refcount;

    if (cl->class_name.string == NULL)
	return;

    if (can_free_class(cl))
    {
	class_free(cl);
	return;
    }

    // If "cl" was created from a generic class that is no longer referenced,
    // then the generic class may be freed now.
    // A NULL name means the generic class is already being freed.
    class_T *base = cl->class_generic_base;
    if (base != NULL && base->class_refcount <= 0
	    && base->class_name.string != NULL && can_free_class(base))
	class_free(base);
}

/*
 * Replace the class in the VAR_CLASS typval "tv" with "cl", which may be
 * NULL.  "cl" is referenced before the old class is unreferenced, that may
 * free "cl" otherwise (e.g. when "cl" was created from the generic class in
 * "tv").
 */
    void
tv_set_class(typval_T *tv, class_T *cl)
{
    class_T	*old_cl = tv->vval.v_class;

    if (cl != NULL)
	++cl->class_refcount;
    tv->v_type = VAR_CLASS;
    tv->vval.v_class = cl;
    class_unref(old_cl);
}

/*
 * Go through the list of all classes and free items without "copyID".
 */
    int
class_free_nonref(int copyID)
{
    int		did_free = FALSE;

    for (class_T *cl = first_class; cl != NULL; cl = next_nonref_class)
    {
	next_nonref_class = cl->class_next_used;
	if ((cl->class_copyID & COPYID_MASK) != (copyID & COPYID_MASK))
	{
	    // Free the class and items it contains.
	    class_free(cl);
	    did_free = TRUE;
	}
    }

    next_nonref_class = NULL;
    return did_free;
}

    int
set_ref_in_classes(int copyID)
{
    for (class_T *cl = first_class; cl != NULL; cl = cl->class_next_used)
	set_ref_in_item_class(cl, copyID, NULL, NULL, NULL);

    return FALSE;
}

static object_T *first_object = NULL;

/*
 * Call this function when an object has been created.  It will be added to the
 * list headed by "first_object".
 */
    void
object_created(object_T *obj)
{
    if (first_object != NULL)
    {
	obj->obj_next_used = first_object;
	first_object->obj_prev_used = obj;
    }
    first_object = obj;
}

/*
 * Call this function when an object has been cleared and is about to be freed.
 * It is removed from the list headed by "first_object".
 */
    static void
object_cleared(object_T *obj)
{
    if (obj->obj_next_used != NULL)
	obj->obj_next_used->obj_prev_used = obj->obj_prev_used;
    if (obj->obj_prev_used != NULL)
	obj->obj_prev_used->obj_next_used = obj->obj_next_used;
    else if (first_object == obj)
	first_object = obj->obj_next_used;
}

/*
 * Free the contents of an object ignoring the reference count.
 */
    static void
object_free_contents(object_T *obj)
{
    class_T *cl = obj->obj_class;

    if (!cl)
	return;

    // Avoid a recursive call, it can happen if "obj" has a circular reference.
    obj->obj_refcount = INT_MAX;

    // the member values are just after the object structure
    typval_T *tv = (typval_T *)(obj + 1);
    for (int i = 0; i < cl->class_obj_member_count; ++i)
	clear_tv(tv + i);
}

    static void
object_free_object(object_T *obj)
{
    class_T *cl = obj->obj_class;

    if (!cl)
	return;

    // Remove from the list headed by "first_object".
    object_cleared(obj);

    vim_free(obj);
    class_unref(cl);
}

    static void
object_free(object_T *obj)
{
    if (in_free_unref_items)
	return;

    object_free_contents(obj);
    object_free_object(obj);
}

/*
 * Unreference an object.
 */
    void
object_unref(object_T *obj)
{
    if (obj != NULL && --obj->obj_refcount <= 0)
	object_free(obj);
}

/*
 * Go through the list of all objects and free items without "copyID".
 */
    int
object_free_nonref(int copyID)
{
    int		did_free = FALSE;

    for (object_T *obj = first_object; obj != NULL; obj = obj->obj_next_used)
    {
	if ((obj->obj_copyID & COPYID_MASK) != (copyID & COPYID_MASK))
	{
	    // Free the object contents.  Object itself will be freed later.
	    object_free_contents(obj);
	    did_free = TRUE;
	}
    }

    return did_free;
}

    void
object_free_items(int copyID)
{
    object_T	*obj_next;

    for (object_T *obj = first_object; obj != NULL; obj = obj_next)
    {
	obj_next = obj->obj_next_used;
	if ((obj->obj_copyID & COPYID_MASK) != (copyID & COPYID_MASK))
	    object_free_object(obj);
    }
}

/*
 * Output message which takes a variable name and the class that defines it.
 * "cl" is that class where the name was found. Search "cl"'s hierarchy to
 * find the defining class.
 */
    void
emsg_var_cl_define(char *msg, char_u *name, size_t len, class_T *cl)
{
    ocmember_T	*m;
    class_T	*cl_def = class_defining_member(cl, name, len, &m);
    if (cl_def != NULL)
	semsg(_(msg), m->ocm_name.string, cl_def->class_name.string);
    else
	emsg(_(e_internal_error_please_report_a_bug));
}

/*
 * Echo a class or object method not found message.
 */
    void
method_not_found_msg(class_T *cl, vartype_T v_type, char_u *name, size_t len)
{
    char_u *method_name = vim_strnsave(name, len);
    if ((v_type == VAR_OBJECT)
	    && (class_method_idx(cl, name, len) >= 0))
    {
	// If this is a class method, then give a different error
	if (*name == '_')
	    semsg(_(e_cannot_access_protected_method_str), method_name);
	else
	    semsg(_(e_class_method_str_accessible_only_using_class_str),
		    method_name, cl->class_name.string);
    }
    else if ((v_type == VAR_CLASS)
	    && (object_method_idx(cl, name, len) >= 0))
    {
	// If this is an object method, then give a different error
	if (*name == '_')
	    semsg(_(e_cannot_access_protected_method_str), method_name);
	else
	    semsg(_(e_object_method_str_accessible_only_using_object_str),
		    method_name, cl->class_name.string);
    }
    else
	semsg(_(e_method_not_found_on_class_str_str), method_name,
		cl->class_name.string);
    vim_free(method_name);
}

/*
 * Echo a class or object member not found message.
 */
    void
member_not_found_msg(class_T *cl, vartype_T v_type, char_u *name, size_t len)
{
    char_u *varname = len ? vim_strnsave(name, len) : vim_strsave(name);

    if (v_type == VAR_OBJECT)
    {
	if (class_member_idx(cl, name, len) >= 0)
	    semsg(_(e_class_variable_str_accessible_only_using_class_str),
		    varname, cl->class_name.string);
	else
	    semsg(_(e_variable_not_found_on_object_str_str), varname,
		    cl->class_name.string);
    }
    else
    {
	if (object_member_idx(cl, name, len) >= 0)
	    semsg(_(e_object_variable_str_accessible_only_using_object_str),
		    varname, cl->class_name.string);
	else
	{
	    if (IS_ENUM(cl))
		semsg(_(e_enum_value_str_not_found_in_enum_str),
			varname, cl->class_name.string);
	    else
		semsg(_(e_class_variable_str_not_found_in_class_str),
			varname, cl->class_name.string);
	}
    }
    vim_free(varname);
}

/*
 * Compile all the class and object methods in "cl".
 */
    void
defcompile_class(class_T *cl)
{
    for (int loop = 1; loop <= 2; ++loop)
    {
	int func_count = loop == 1 ? cl->class_class_function_count
						: cl->class_obj_method_count;
	for (int i = 0; i < func_count; i++)
	{
	    ufunc_T *ufunc = loop == 1 ? cl->class_class_functions[i]
						: cl->class_obj_methods[i];
	    // Don't compile abstract methods
	    if (!IS_ABSTRACT_METHOD(ufunc))
		defcompile_function(ufunc, cl);
	}
    }
}

/*
 * Compile all the classes defined in the current script
 */
    void
defcompile_classes_in_script(void)
{
    for (class_T *cl = first_class; cl != NULL; cl = cl->class_next_used)
    {
	if (eval_variable(cl->class_name.string, 0, 0, NULL, NULL,
			EVAL_VAR_NOAUTOLOAD | EVAL_VAR_NO_FUNC) != FAIL)
	    defcompile_class(cl);
    }
}

/*
 * Returns TRUE if "name" is the name of a class.  The typval for the class is
 * returned in "rettv".  For "GenericClass<type>" the class with the specified
 * types is returned.  When the types are invalid an error is given, TRUE is
 * returned and the class in "rettv" is NULL.
 */
    int
is_class_name(char_u *name, typval_T *rettv)
{
    char_u  *p = name;

    rettv->v_type = VAR_UNKNOWN;

    while (ASCII_ISALNUM(*p) || *p == '_')
	++p;
    // "GenericClass<type>.Method" is a method, not a class
    // "GenericClass<type>", not followed by ".member"
    if (*p == '<' && p > name && skip_generic_class_member(name, p, 0) == p)
    {
	if (eval_variable(name, (int)(p - name), 0, rettv, NULL,
			    EVAL_VAR_NOAUTOLOAD | EVAL_VAR_NO_FUNC
						| EVAL_VAR_NO_GENERIC) == FAIL
		|| rettv->v_type != VAR_CLASS)
	    return FALSE;

	class_T *new_cl = eval_generic_class(rettv->vval.v_class, &p, NULL);
	if (new_cl != NULL && *skipwhite(p) != NUL)
	{
	    semsg(_(e_trailing_characters_str), p);
	    new_cl = NULL;
	}
	tv_set_class(rettv, new_cl);
	return TRUE;
    }

    if (eval_variable(name, 0, 0, rettv, NULL, EVAL_VAR_NOAUTOLOAD |
						EVAL_VAR_NO_FUNC) != FAIL)
	return rettv->v_type == VAR_CLASS;
    return FALSE;
}

/*
 * A hash table is used to lookup a generic class with specific types.
 * The specific type names are used as the key.
 */
typedef struct gcitem_S gcitem_T;
struct gcitem_S
{
    class_T	*gci_cl;
    int		gci_invalid;	// creating "gci_cl" failed
    gcitem_T	*gci_prev;	// previous failed attempt or NULL
    char_u	gci_name[1];	// actually longer
};
#define GCITEM_KEY_OFF	offsetof(gcitem_T, gci_name)
#define HI2GCITEM(hi)	((gcitem_T *)((hi)->hi_key - GCITEM_KEY_OFF))

/*
 * Return the next used item after "hi" in the table "ht" of a generic class,
 * the first one when "hi" is NULL.  Returns NULL when there are no more.
 * The item "hi" may have been freed or removed.
 */
    static hashitem_T *
gcitem_next(hashtab_T *ht, hashitem_T *hi)
{
    hashitem_T	*end;

    // The table of a class that is not generic may not be initialized.
    if (ht->ht_array == NULL || ht->ht_used == 0)
	return NULL;
    end = ht->ht_array + ht->ht_mask + 1;
    for (hi = hi == NULL ? ht->ht_array : hi + 1; hi < end; ++hi)
	if (!HASHITEM_EMPTY(hi))
	    return hi;
    return NULL;
}

// Loop over the used items "hi" in the table "ht" of a generic class, use
// HI2GCITEM(hi) for the item.
#define FOR_ALL_GCITEMS(ht, hi) \
    for ((hi) = gcitem_next((ht), NULL); (hi) != NULL; \
						(hi) = gcitem_next((ht), (hi)))

/*
 * Make "cl" a generic class with the type variables in "gatab".  The type
 * variables are moved from "gatab" to "cl".
 */
    static void
generic_class_init(class_T *cl, generic_args_tab_T *gatab)
{
    cl->class_flags |= CLASS_GENERIC;
    cl->class_generic_argcount = gatab->gat_args.ga_len;
    cl->class_generic_args = (generic_T *)gatab->gat_args.ga_data;
    ga_init(&gatab->gat_args);	// remove the reference to the args
    cl->class_generic_param_types = (type_T *)gatab->gat_param_types.ga_data;
    ga_init(&gatab->gat_param_types);	// remove the reference
    ga_init(&cl->class_generic_arg_types);
    hash_init(&cl->class_generic_table);
}

/*
 * Unreference the concrete class of "gcitem" and free it, including the
 * previous failed attempts.
 */
    static void
gcitem_free(gcitem_T *gcitem)
{
    while (gcitem != NULL)
    {
	gcitem_T *prev = gcitem->gci_prev;

	class_unref(gcitem->gci_cl);
	vim_free(gcitem);
	gcitem = prev;
    }
}

/*
 * Unreference all concrete classes in the generic class table of "cl" and
 * clear the table.
 */
    static void
free_generic_classtab(class_T *cl)
{
    hashtab_T	*ht = &cl->class_generic_table;
    hashitem_T	*hi;

    FOR_ALL_GCITEMS(ht, hi)
	gcitem_free(HI2GCITEM(hi));

    hash_clear(ht);
}

/*
 * Return TRUE if "type" uses one of the type variables of the generic class
 * "cl".
 */
    static int
type_uses_class_type_vars(type_T *type, class_T *cl)
{
    if (type == NULL)
	return FALSE;
    for (int i = 0; i < cl->class_generic_argcount; i++)
	if (type == &cl->class_generic_param_types[i])
	    return TRUE;
    if (type_uses_class_type_vars(type->tt_member, cl))
	return TRUE;
    if (type->tt_args != NULL)
	for (int i = 0; i < type->tt_argcount; i++)
	    if (type_uses_class_type_vars(type->tt_args[i], cl))
		return TRUE;
    return FALSE;
}

/*
 * If "pcl" was created with the type variables of the generic class "cl"
 * (e.g. "A<T>" for "class B<T> extends A<T>"), remove it from the table of
 * its generic class.  It is detached from the generic class, which is added
 * to "bases" with a reference, the caller must unreference it.
 */
    static void
generic_class_detach_parent(
    class_T	*cl,
    class_T	*pcl,
    garray_T	*bases)
{
    class_T	*base = pcl->class_generic_base;
    int		i;

    if (base == NULL)
	return;
    for (i = 0; i < pcl->class_generic_argcount; ++i)
	if (type_uses_class_type_vars(pcl->class_generic_args[i].gt_type, cl))
	    break;
    if (i == pcl->class_generic_argcount)
	return;

    hashtab_T	*ht = &base->class_generic_table;
    hashitem_T	*hi;

    FOR_ALL_GCITEMS(ht, hi)
    {
	gcitem_T *gcitem = HI2GCITEM(hi);
	if (gcitem->gci_cl == pcl)
	{
	    // Keep the generic class until all the classes are removed, then
	    // it may be freed, see generic_class_remove_parents().
	    for (i = 0; i < bases->ga_len; ++i)
		if (((class_T **)bases->ga_data)[i] == base)
		    break;
	    if (i == bases->ga_len && ga_grow(bases, 1) == OK)
	    {
		((class_T **)bases->ga_data)[bases->ga_len++] = base;
		++base->class_refcount;
	    }
	    hash_remove(ht, hi, "generic class");
	    // "pcl" may still be used by "cl", it must not use the generic
	    // class anymore.
	    pcl->class_generic_base = NULL;
	    gcitem_free(gcitem);
	    return;
	}
    }
}

/*
 * Remove the classes created with the type variables of the generic class
 * "cl" (e.g. "A<T>" for "class B<T> extends A<T>") from the table of their
 * generic class: the parent class "parent", its parent classes and the
 * interfaces of all these, and the "intf_count" interfaces in "intfs".
 * Their types refer to the type variables of "cl", which are going to be
 * freed.
 */
    static void
generic_class_remove_parents(
    class_T	*cl,
    class_T	*parent,
    class_T	**intfs,
    int		intf_count)
{
    garray_T	bases;

    ga_init2(&bases, sizeof(class_T *), 4);

    // The classes are still referenced by "cl" or by the caller.
    for (int i = 0; i < intf_count; ++i)
	for (class_T *ifcl = intfs[i]; ifcl != NULL;
						    ifcl = ifcl->class_extends)
	    generic_class_detach_parent(cl, ifcl, &bases);
    for (class_T *p = parent; p != NULL; p = p->class_extends)
    {
	generic_class_detach_parent(cl, p, &bases);
	for (int i = 0; i < p->class_interface_count; ++i)
	    for (class_T *ifcl = p->class_interfaces_cl[i]; ifcl != NULL;
						    ifcl = ifcl->class_extends)
		generic_class_detach_parent(cl, ifcl, &bases);
    }

    // A generic class may be freed now that its concrete classes are removed.
    for (int i = 0; i < bases.ga_len; ++i)
	class_unref(((class_T **)bases.ga_data)[i]);
    ga_clear(&bases);
}

/*
 * Returns TRUE if one of the concrete classes of the generic class "cl" is
 * referenced from outside of the generic class table, e.g. by an object.
 */
    static int
generic_class_in_use(class_T *cl)
{
    hashtab_T	*ht = &cl->class_generic_table;
    hashitem_T	*hi;

    FOR_ALL_GCITEMS(ht, hi)
	for (gcitem_T *gcitem = HI2GCITEM(hi); gcitem != NULL;
						    gcitem = gcitem->gci_prev)
	{
	    class_T *gcl = gcitem->gci_cl;

	    // one reference is from the generic class table
	    if (gcl->class_refcount - 1 > class_get_selfrefs(gcl))
		return TRUE;
	}

    return FALSE;
}

/*
 * Free the generic types, the type arguments and the concrete classes of the
 * generic class "cl".
 */
    static void
generic_class_clear_items(class_T *cl)
{
    VIM_CLEAR(cl->class_generic_param_types);
    clear_type_list(&cl->class_generic_arg_types);
    for (int i = 0; i < cl->class_generic_argcount; i++)
	VIM_CLEAR(cl->class_generic_args[i].gt_name);
    VIM_CLEAR(cl->class_generic_args);
    free_generic_classtab(cl);
}

/*
 * Searches for a generic type with the given name "gt_name" in the generic
 * class "cl" or a concrete class created from it.
 *
 * Returns:
 *   Pointer to the type_T representing the found generic type,
 *   or NULL if the type is not found.
 */
    type_T *
find_generic_type_in_class(char_u *gt_name, size_t name_len, class_T *cl)
{
    int idx = find_generic_arg_idx(cl->class_generic_args,
				cl->class_generic_argcount, gt_name, name_len);
    return idx < 0 ? NULL : cl->class_generic_args[idx].gt_type;
}

/*
 * Copy the "count" variables in "members" to a new array in "new_members"
 * for class "new_cl" and set "new_count".  The name, type and initializer are
 * copied.  Returns OK or FAIL on memory allocation failure.
 */
    static int
clone_oc_vars(
    class_T	*new_cl,
    ocmember_T	*members,
    int		count,
    ocmember_T	**new_members,
    int		*new_count)
{
    *new_members = NULL;
    *new_count = 0;

    if (count == 0)
	return OK;

    *new_members = ALLOC_CLEAR_MULT(ocmember_T, count);
    if (*new_members == NULL)
	return FAIL;

    // The count is incremented for each copied variable, on failure only
    // those are freed.
    for (int i = 0; i < count; i++)
    {
	ocmember_T	*m = &members[i];
	ocmember_T	*new_m = *new_members + i;

	*new_m = *m;
	new_m->ocm_name.string = vim_strnsave(m->ocm_name.string,
							m->ocm_name.length);
	new_m->ocm_init = m->ocm_init == NULL ? NULL
						: vim_strsave(m->ocm_init);
	if (new_m->ocm_name.string == NULL
			|| (m->ocm_init != NULL && new_m->ocm_init == NULL))
	{
	    vim_free(new_m->ocm_name.string);
	    vim_free(new_m->ocm_init);
	    return FAIL;
	}
	new_m->ocm_type = copy_type_deep(m->ocm_type,
						&new_cl->class_type_list);
	++*new_count;
	// out of memory when the type was not copied
	if (new_m->ocm_type == m->ocm_type)
	    return FAIL;
    }

    return OK;
}

/*
 * Copy the "count" functions in "funcs" to a new array in "new_funcs" for
 * class "new_cl" and set "new_count".  The first "count_child" functions are
 * defined in the class itself.  Returns OK or FAIL on memory allocation
 * failure, "new_count" is the number of functions copied then.
 */
    static int
clone_func_array(
    class_T	*new_cl,
    ufunc_T	**funcs,
    int		count,
    int		count_child,
    ufunc_T	***new_funcs,
    int		*new_count)
{
    *new_funcs = NULL;
    *new_count = 0;

    if (count == 0)
	return OK;

    *new_funcs = ALLOC_MULT(ufunc_T *, count);
    if (*new_funcs == NULL)
	return FAIL;

    for (int i = 0; i < count; i++)
    {
	ufunc_T *fp = copy_function(funcs[i], 0);

	if (fp == NULL)
	    return FAIL;
	(*new_funcs)[i] = fp;
	++*new_count;
	fp->uf_class = new_cl;
	if (i < count_child)
	    fp->uf_defclass = new_cl;
    }

    return OK;
}

/*
 * Copy the class functions and object methods of class "cl" to "new_cl".
 * Returns OK or FAIL on memory allocation failure.
 */
    static int
clone_oc_methods(class_T *cl, class_T *new_cl)
{
    // the functions defined in the class itself come first
    new_cl->class_class_function_count_child =
					cl->class_class_function_count_child;
    new_cl->class_obj_method_count_child = cl->class_obj_method_count_child;

    if (clone_func_array(new_cl, cl->class_class_functions,
		cl->class_class_function_count,
		cl->class_class_function_count_child,
		&new_cl->class_class_functions,
		&new_cl->class_class_function_count) == FAIL)
	return FAIL;
    return clone_func_array(new_cl, cl->class_obj_methods,
		cl->class_obj_method_count,
		cl->class_obj_method_count_child,
		&new_cl->class_obj_methods,
		&new_cl->class_obj_method_count);
}

/*
 * Clone the interface-to-class lookup tables of class "cl" in interface or
 * parent class "ifcl" for "new_cl" in "new_ifcl".  "new_ifcl" is "ifcl" or a
 * concrete class of the same generic class, with the same layout.
 *
 * Returns:
 *   OK on success, FAIL on memory allocation failure
 */
    static int
clone_if2cl_values(
    class_T	*cl,
    class_T	*new_cl,
    class_T	*ifcl,
    class_T	*new_ifcl)
{
    // loop 1: table for members, loop 2: table for methods
    for (int loop = 1; loop <= 2; ++loop)
    {
	int	    is_method = loop == 2;
	int	    count = is_method ? new_ifcl->class_obj_method_count
					    : new_ifcl->class_obj_member_count;
	itf2class_T *cl_if2cl;

	// Find the table of "cl".  If there is none, then the table of a
	// parent class is used and that also works for "new_cl".
	for (cl_if2cl = ifcl->class_itf2class; cl_if2cl != NULL;
					    cl_if2cl = cl_if2cl->i2c_next)
	    if (cl_if2cl->i2c_class == cl
				    && cl_if2cl->i2c_is_method == is_method)
		break;
	if (cl_if2cl == NULL)
	    continue;

	itf2class_T *if2cl = alloc_clear(sizeof(itf2class_T)
							+ count * sizeof(int));
	if (if2cl == NULL)
	    return FAIL;
	// "new_cl" has the members and methods in the same order as "cl"
	mch_memmove((int *)(if2cl + 1), (int *)(cl_if2cl + 1),
							count * sizeof(int));
	if2cl->i2c_next = new_ifcl->class_itf2class;
	new_ifcl->class_itf2class = if2cl;
	if2cl->i2c_class = new_cl;
	if2cl->i2c_is_method = is_method;
    }

    return OK;
}

/*
 * Copy the lookup tables of class "cl" in its interfaces and parent classes
 * for "new_cl" to the corresponding interfaces and parent classes of
 * "new_cl".  Returns OK or FAIL on memory allocation failure.
 */
    static int
clone_lookup_tables(class_T *cl, class_T *new_cl)
{
    // update the lookup table for all the implemented interfaces
    for (int i = 0; i < cl->class_interface_count; ++i)
    {
	class_T *ifcl = cl->class_interfaces_cl[i];
	class_T *new_ifcl = new_cl->class_interfaces_cl[i];

	// update the lookup table for this interface and all its super
	// interfaces.
	while (ifcl != NULL && new_ifcl != NULL)
	{
	    if (clone_if2cl_values(cl, new_cl, ifcl, new_ifcl) == FAIL)
		return FAIL;

	    ifcl = ifcl->class_extends;
	    new_ifcl = new_ifcl->class_extends;
	}
    }

    // Update the entire lineage of extended classes, if any.
    class_T *pclass = cl->class_extends;
    class_T *new_pclass = new_cl->class_extends;
    while (pclass != NULL && new_pclass != NULL)
    {
	if (clone_if2cl_values(cl, new_cl, pclass, new_pclass) == FAIL)
	    return FAIL;

	pclass = pclass->class_extends;
	new_pclass = new_pclass->class_extends;
    }

    return OK;
}

/*
 * Copy the names of the generic types of class "cl" to "new_cl".  The types
 * are set by generic_class_add().
 * Returns OK on success, FAIL on memory allocation failure.
 */
    static int
clone_generic_arg_names(class_T *cl, class_T *new_cl)
{
    new_cl->class_generic_args = ALLOC_CLEAR_MULT(generic_T,
						cl->class_generic_argcount);
    if (new_cl->class_generic_args == NULL)
	return FAIL;

    new_cl->class_generic_argcount = cl->class_generic_argcount;
    for (int i = 0; i < cl->class_generic_argcount; i++)
    {
	new_cl->class_generic_args[i].gt_name =
				vim_strsave(cl->class_generic_args[i].gt_name);
	if (new_cl->class_generic_args[i].gt_name == NULL)
	    return FAIL;
    }

    return OK;
}

/*
 * Make a copy of class "cl", with "extra_namelen" extra bytes for the name
 * (for the type arguments).  The lookup tables and the class variable values
 * are set by generic_class_add().  Returns NULL on memory allocation failure.
 */
    static class_T *
clone_class(class_T *cl, size_t extra_namelen)
{
    int		i;

    class_T *new_cl = ALLOC_CLEAR_ONE(class_T);
    if (new_cl == NULL)
	return NULL;

    // "class_name.length" does not include the NUL
    new_cl->class_name.length = cl->class_name.length + extra_namelen;
    new_cl->class_name.string = alloc(new_cl->class_name.length + 1);
    if (new_cl->class_name.string == NULL)
    {
	vim_free(new_cl);
	return NULL;
    }
    STRNCPY(new_cl->class_name.string, cl->class_name.string,
	    cl->class_name.length);

    new_cl->class_flags = cl->class_flags;
    new_cl->class_flags &= ~CLASS_GENERIC;
    new_cl->class_refcount = 1;

    new_cl->class_type.tt_type = VAR_CLASS;
    new_cl->class_type.tt_class = new_cl;
    new_cl->class_object_type.tt_type = VAR_OBJECT;
    new_cl->class_object_type.tt_class = new_cl;

    ga_init2(&new_cl->class_type_list, sizeof(type_T *), 10);

    // Copy the extended class
    new_cl->class_extends = cl->class_extends;
    if (new_cl->class_extends != NULL)
	new_cl->class_extends->class_refcount++;

    // Copy the interface classes
    if (cl->class_interface_count > 0)
    {
	new_cl->class_interfaces =
	    ALLOC_CLEAR_MULT(char_u *, cl->class_interface_count);
	new_cl->class_interfaces_cl = ALLOC_CLEAR_MULT(class_T *,
						    cl->class_interface_count);
	if (new_cl->class_interfaces == NULL
				    || new_cl->class_interfaces_cl == NULL)
	{
	    VIM_CLEAR(new_cl->class_interfaces);
	    VIM_CLEAR(new_cl->class_interfaces_cl);
	    goto fail;
	}
	new_cl->class_interface_count = cl->class_interface_count;

	for (i = 0; i < cl->class_interface_count; ++i)
	{
	    new_cl->class_interfaces[i] = vim_strsave(cl->class_interfaces[i]);
	    if (new_cl->class_interfaces[i] == NULL)
		goto fail;

	    new_cl->class_interfaces_cl[i] = cl->class_interfaces_cl[i];
	    new_cl->class_interfaces_cl[i]->class_refcount++;
	}
    }

    // Copy the object and class variables
    if (clone_oc_vars(new_cl, cl->class_class_members,
		cl->class_class_member_count,
		&new_cl->class_class_members,
		&new_cl->class_class_member_count) == FAIL)
	goto fail;

    if (clone_oc_vars(new_cl, cl->class_obj_members,
		cl->class_obj_member_count,
		&new_cl->class_obj_members,
		&new_cl->class_obj_member_count) == FAIL)
	goto fail;

    // Allocate the class member typvals.  They are initialized after the
    // types are known, see generic_class_add().
    if (cl->class_class_member_count > 0)
    {
	new_cl->class_members_tv = ALLOC_CLEAR_MULT(typval_T,
						cl->class_class_member_count);
	if (new_cl->class_members_tv == NULL)
	    goto fail;
    }

    if (clone_oc_methods(cl, new_cl) == FAIL)
	goto fail;

    // The lookup tables are created after the parent class and interfaces
    // are known, see generic_class_add().

    if (clone_generic_arg_names(cl, new_cl) == FAIL)
	goto fail;

    update_builtin_method_index(new_cl);

    class_created(new_cl);

    return new_cl;

fail:
    class_free(new_cl);
    return NULL;
}

/*
 * Set the CLASS_EXTENDED flag in class "cl".  When "cl" is a concrete class
 * of a generic class, also set it in the generic class and all its concrete
 * classes: each of them can be the parent class of a concrete class of the
 * class extending "cl".
 */
    static void
set_class_extended(class_T *cl)
{
    class_T	*base = cl->class_generic_base;

    cl->class_flags |= CLASS_EXTENDED;
    if (base == NULL)
	return;

    base->class_flags |= CLASS_EXTENDED;

    hashtab_T	*ht = &base->class_generic_table;
    hashitem_T	*hi;

    // The previous failed attempts ("gci_prev") are not used as a parent
    // class, they don't need the flag.
    FOR_ALL_GCITEMS(ht, hi)
	HI2GCITEM(hi)->gci_cl->class_flags |= CLASS_EXTENDED;
}

/*
 * Return TRUE if class "cl" was created from a generic class with a type
 * argument that uses a type variable, e.g. "A<T>" for "class B<T> extends
 * A<T>".  Such a class is only used to create the concrete classes of "B".
 */
    int
class_has_type_var_args(class_T *cl)
{
    if (cl->class_generic_base == NULL)
	return FALSE;
    for (int i = 0; i < cl->class_generic_argcount; i++)
	if (type_has_generic(cl->class_generic_args[i].gt_type))
	    return TRUE;
    return FALSE;
}

/*
 * Return the class to use in the concrete class "new_cl" of the generic class
 * "cl" for "pcl", the parent class or an interface of "cl".  When "pcl" was
 * created from a generic class with type arguments using the type variables
 * of "cl" (e.g. "A<T>" in "class B<T> extends A<T>"), then the concrete class
 * with the types of "new_cl" is returned (e.g. "A<number>" for "B<number>").
 * Otherwise "pcl" is returned.  Returns NULL on failure.
 */
    static class_T *
generic_class_parent(class_T *cl, class_T *new_cl, class_T *pcl)
{
    class_T	*base = pcl->class_generic_base;
    int		argcount = pcl->class_generic_argcount;
    int		i;

    if (!class_has_type_var_args(pcl))
	return pcl;	// not generic or the type arguments are concrete types

    type_T	**args = ALLOC_MULT(type_T *, argcount);
    garray_T	type_list;
    class_T	*ret = NULL;
    int		failed = FALSE;

    if (args == NULL)
	return NULL;
    ga_init2(&type_list, sizeof(type_T *), 10);

    for (i = 0; i < argcount; i++)
    {
	type_T *gt = pcl->class_generic_args[i].gt_type;

	args[i] = copy_type_deep(gt, &type_list);
	// When out of memory "gt" is returned, it must not be changed.  A type
	// variable itself is replaced without a copy.
	if (args[i] == gt && gt->tt_type != VAR_ANY)
	{
	    failed = TRUE;
	    break;
	}
	update_generic_type(cl, new_cl, NULL, NULL, gt, &args[i], NULL);
	if (type_has_generic(args[i]))
	    break;	// not a type variable of "cl"
    }
    if (failed)
	ret = NULL;
    else if (i == argcount)
	ret = generic_class_get_with_types(base, args, argcount);
    else
	ret = pcl;

    vim_free(args);
    clear_type_list(&type_list);
    return ret;
}

/*
 * Use the concrete parent class and interfaces for the concrete class
 * "new_cl" of the generic class "cl" and create the lookup tables.
 * Returns OK or FAIL.
 */
    static int
generic_class_set_parents(class_T *cl, class_T *new_cl)
{
    // loop over the parent class (i == -1) and the interfaces
    for (int i = -1; i < new_cl->class_interface_count; ++i)
    {
	class_T **pclp = i < 0 ? &new_cl->class_extends
					    : &new_cl->class_interfaces_cl[i];
	if (*pclp == NULL)
	    continue;

	class_T *pcl = generic_class_parent(cl, new_cl, *pclp);
	if (pcl == NULL)
	    return FAIL;
	if (pcl != *pclp)
	{
	    ++pcl->class_refcount;
	    class_unref(*pclp);
	    *pclp = pcl;
	}
    }

    // The methods inherited from a parent class are defined in the
    // corresponding concrete parent class.
    for (int i = new_cl->class_obj_method_count_child;
				    i < new_cl->class_obj_method_count; ++i)
    {
	ufunc_T *fp = new_cl->class_obj_methods[i];
	class_T *p = cl->class_extends;
	class_T *new_p = new_cl->class_extends;

	for ( ; p != NULL && new_p != NULL;
			    p = p->class_extends, new_p = new_p->class_extends)
	    if (fp->uf_defclass == p)
	    {
		fp->uf_defclass = new_p;
		break;
	    }
    }

    return clone_lookup_tables(cl, new_cl);
}

/*
 * Check the signature of the methods in the concrete class "new_cl" that
 * override a method in the parent class.  The types of a generic class are
 * only known in a concrete class.
 * Returns TRUE if the signatures match.
 */
    static int
generic_class_check_overrides(class_T *new_cl)
{
    class_T *pcl = new_cl->class_extends;

    if (pcl == NULL)
	return TRUE;

    for (int ci = 0; ci < new_cl->class_obj_method_count_child; ++ci)
    {
	ufunc_T *cf = new_cl->class_obj_methods[ci];

	for (int pi = 0; pi < pcl->class_obj_method_count; ++pi)
	{
	    ufunc_T *pf = pcl->class_obj_methods[pi];

	    if (STRCMP(pf->uf_name, cf->uf_name) == 0)
	    {
		where_T where = WHERE_INIT;

		where.wt_func_name = (char *)pf->uf_name;
		where.wt_kind = WT_METHOD;
		if (check_type(pf->uf_func_type, cf->uf_func_type, TRUE,
								where) == FAIL)
		    return FALSE;
	    }
	}
    }

    return TRUE;
}

/*
 * Check the variables and methods of the concrete class "new_cl" against its
 * interfaces.  The types of a generic class are only known in a concrete
 * class.
 * Returns TRUE if they match.
 */
    static int
generic_class_check_interfaces(class_T *new_cl)
{
    garray_T	members_ga;
    garray_T	methods_ga;

    // The variables and methods include the ones from the parent classes.
    ga_init(&members_ga);
    members_ga.ga_data = new_cl->class_obj_members;
    members_ga.ga_len = new_cl->class_obj_member_count;
    ga_init(&methods_ga);
    methods_ga.ga_data = new_cl->class_obj_methods;
    methods_ga.ga_len = new_cl->class_obj_method_count;

    for (int i = 0; i < new_cl->class_interface_count; ++i)
	for (class_T *ifcl = new_cl->class_interfaces_cl[i]; ifcl != NULL;
						    ifcl = ifcl->class_extends)
	    if (!validate_interface_variables(ifcl->class_name.string, ifcl,
							    &members_ga, NULL)
		    || !validate_interface_methods(ifcl->class_name.string,
						    ifcl, &methods_ga, NULL))
		return FALSE;

    return TRUE;
}

/*
 * Replace the type variables of the generic class "cl" in the types of the
 * variables and methods of "new_cl", a copy of "cl", with the types of the
 * type arguments in "gatab".  Returns OK or FAIL.
 */
    static int
generic_class_set_types(
    class_T		*cl,
    class_T		*new_cl,
    generic_args_tab_T	*gatab)
{
    int		i;

    // Replace the t_any generic types with the actual types
    for (i = 0; i < cl->class_generic_argcount; i++)
	new_cl->class_generic_args[i].gt_type =
			((generic_T *)gatab->gat_args.ga_data)[i].gt_type;

    // Update the generic types (if any) in the class and object variables
    for (i = 0; i < cl->class_class_member_count; i++)
	update_generic_type(cl, new_cl, NULL, NULL,
				cl->class_class_members[i].ocm_type,
			    &new_cl->class_class_members[i].ocm_type, NULL);
    for (i = 0; i < cl->class_obj_member_count; i++)
	update_generic_type(cl, new_cl, NULL, NULL,
				cl->class_obj_members[i].ocm_type,
				&new_cl->class_obj_members[i].ocm_type, NULL);

    // Update the generic types (if any) in the class methods
    for (i = 0; i < cl->class_class_function_count; i++)
    {
	ufunc_T *fp = cl->class_class_functions[i];
	ufunc_T *new_fp = new_cl->class_class_functions[i];

	if (update_func_generic_types(cl, new_cl, fp, new_fp) == FAIL)
	    return FAIL;
	// The constructor returns an object of "new_cl".  This is also set
	// when it is compiled, but it may be used before that, e.g. in an
	// object variable initializer.  The function type was not copied
	// when out of memory.
	if (IS_CONSTRUCTOR_METHOD(new_fp))
	{
	    type_T *ft = new_fp->uf_func_type;

	    new_fp->uf_ret_type = &new_cl->class_object_type;
	    if (ft != NULL && ft != fp->uf_func_type
				       && (ft->tt_flags & TTFLAG_STATIC) == 0)
		ft->tt_member = &new_cl->class_object_type;
	}
    }

    // Update the generic types (if any) in the object methods
    for (i = 0; i < cl->class_obj_method_count; i++)
    {
	ufunc_T *fp = cl->class_obj_methods[i];
	ufunc_T *new_fp = new_cl->class_obj_methods[i];

	// If it is a builtin function, check the signature
	if (update_func_generic_types(cl, new_cl, fp, new_fp) == FAIL
		|| (SAFE_islower(*new_fp->uf_name)
		    && !object_check_builtin_method_sig(new_fp)))
	    return FAIL;
    }

    return OK;
}

/*
 * Resolve the object types using a generic class in the variables and
 * methods of class "cl", see resolve_generic_obj_type().  Returns OK or FAIL.
 */
    static int
class_resolve_generic_types(class_T *cl)
{
    int		i;

    for (i = 0; i < cl->class_class_member_count; i++)
	if (resolve_generic_obj_type(cl->class_class_members[i].ocm_type)
								      == FAIL)
	    return FAIL;
    for (i = 0; i < cl->class_obj_member_count; i++)
	if (resolve_generic_obj_type(cl->class_obj_members[i].ocm_type)
								      == FAIL)
	    return FAIL;
    for (i = 0; i < cl->class_class_function_count; i++)
	if (ufunc_resolve_generic_types(cl->class_class_functions[i]) == FAIL)
	    return FAIL;
    for (i = 0; i < cl->class_obj_method_count; i++)
	if (ufunc_resolve_generic_types(cl->class_obj_methods[i]) == FAIL)
	    return FAIL;
    return OK;
}

/*
 * Create the concrete class of the generic class "cl" for the type arguments
 * in "gatab" and add it to the generic class table with "key", see
 * generic_args_key().  The first "typeslen" bytes of "key" are used for the
 * class name.  Returns NULL on failure, an error was given then (except for
 * memory allocation failure).
 */
    static class_T *
generic_class_add(
    class_T		*cl,
    char_u		*key,
    size_t		typeslen,
    generic_args_tab_T	*gatab)
{
    hashtab_T	*ht = &cl->class_generic_table;
    long_u	hash;
    hashitem_T	*hi;

    class_T *new_cl = clone_class(cl, typeslen + 2);
    if (new_cl == NULL)
	return NULL;

    new_cl->class_generic_arg_types = gatab->gat_arg_types;
    // now that the type arguments are copied, remove the reference to the
    // type arguments
    ga_init(&gatab->gat_arg_types);

    // Create a new name for the class: name<type1, type2...>
    size_t  namelen = cl->class_name.length;
    new_cl->class_name.string[namelen] = '<';
    mch_memmove(new_cl->class_name.string + namelen + 1, key, typeslen);
    new_cl->class_name.string[namelen + typeslen + 1] = '>';
    new_cl->class_name.string[namelen + typeslen + 2] = NUL;

    new_cl->class_generic_base = cl;

    size_t	keylen = STRLEN(key);
    gcitem_T	*gcitem = NULL;

    if (generic_class_set_types(cl, new_cl, gatab) == OK)
	gcitem = alloc(sizeof(gcitem_T) + keylen);
    if (gcitem == NULL)
    {
	// Not in the table yet, nothing refers to "new_cl".
	class_free(new_cl);
	return NULL;
    }
    STRCPY(gcitem->gci_name, key);
    gcitem->gci_cl = new_cl;
    gcitem->gci_invalid = FALSE;
    gcitem->gci_prev = NULL;

    // Add the class to the table before creating the parent class, the
    // interfaces and the types, these may refer to this class itself (e.g.
    // "class Foo<T> implements Cmp<Foo<T>>").  Other classes may refer to
    // the class from now on, thus on failure the class is kept in the table.
    // A previous failed attempt is replaced, so that using the class gives
    // the errors again.
    hash = hash_hash(key);
    hi = hash_lookup(ht, key, hash);
    if (!HASHITEM_EMPTY(hi))
    {
	gcitem->gci_prev = HI2GCITEM(hi);
	hi->hi_key = gcitem->gci_name;
    }
    else
	hash_add_item(ht, hi, gcitem->gci_name, hash);

    // The parent class and the interfaces may use the type variables.
    if (generic_class_set_parents(cl, new_cl) == FAIL)
	goto fail;

    // Resolve the object types using a generic class.  When creating one of
    // these classes fails this class cannot be used either.  Check the
    // method types after resolving them.
    if (class_resolve_generic_types(new_cl) == FAIL
	    || !generic_class_check_overrides(new_cl)
	    || !generic_class_check_interfaces(new_cl))
	goto fail;

    // Initialize the class variables, now that the types are known.  A type
    // variable used in an initializer refers to the type of this class.
    // Not when a type argument uses a type variable, the class variables of
    // that class are not used and the initializers must not run.
    if (new_cl->class_class_member_count > 0
					    && !class_has_type_var_args(new_cl))
    {
	type_resolve_ctx_T	save_trctx;
	int			r;

	save_type_resolve_ctx(&save_trctx);
	set_type_resolve_ctx(new_cl, NULL);
	r = add_class_members(new_cl, NULL, &new_cl->class_type_list);
	restore_type_resolve_ctx(&save_trctx);
	if (r == FAIL)
	    goto fail;
    }

    return new_cl;

fail:
    gcitem->gci_invalid = TRUE;
    return NULL;
}

/*
 * Get the concrete class for the generic class "cl" with the type arguments
 * "args[argcount]".  The type arguments must be concrete types.
 * Returns NULL on failure.
 */
    static class_T *
generic_class_get_with_types(class_T *cl, type_T **args, int argcount)
{
    generic_args_tab_T	gatab;
    class_T		*new_cl = NULL;

    generic_args_table_init(&gatab);

    for (int i = 0; i < argcount; i++)
    {
	// Use the concrete class for an object type, the key must not depend
	// on whether the type was resolved.
	type_T *type = copy_type_deep(args[i], &gatab.gat_arg_types);

	// out of memory when "args[i]" is returned, it must not be changed
	if (type == args[i] || resolve_generic_obj_type(type) == FAIL
		|| generic_args_table_add(&gatab, type) == FAIL)
	    goto done;
    }

    new_cl = generic_class_get(cl, &gatab);

done:
    generic_args_table_clear(&gatab);
    return new_cl;
}

/*
 * Resolve the object types in "type" which use a generic class with type
 * arguments (e.g. "Pair<A, B>").  When none of the type arguments is a
 * generic type anymore, the type is changed to use the concrete class
 * (e.g. "Pair<number, string>").  The type is changed in place.
 * Returns FAIL when creating a concrete class failed, an error was given
 * then (except for memory allocation failure).
 */
    int
resolve_generic_obj_type(type_T *type)
{
    if (type == NULL || (type->tt_flags & TTFLAG_STATIC))
	return OK;

    if (type->tt_member != NULL
			&& resolve_generic_obj_type(type->tt_member) == FAIL)
	return FAIL;
    if (type->tt_args != NULL)
	for (int i = 0; i < type->tt_argcount; i++)
	    if (resolve_generic_obj_type(type->tt_args[i]) == FAIL)
		return FAIL;

    if (type->tt_type != VAR_OBJECT || type->tt_class == NULL
	    || !IS_GENERIC_CLASS(type->tt_class) || type->tt_args == NULL
	    || type_has_generic(type))
	return OK;

    class_T *cl = generic_class_get_with_types(type->tt_class, type->tt_args,
							type->tt_argcount);
    if (cl == NULL)
	return FAIL;

    type->tt_class = cl;
    type->tt_args = NULL;
    type->tt_argcount = 0;
    return OK;
}

/*
 * Resolve the object types using a generic class in the argument types,
 * return type and function type of "fp".  Returns OK or FAIL, see
 * resolve_generic_obj_type().
 */
    int
ufunc_resolve_generic_types(ufunc_T *fp)
{
    // "uf_arg_types" is NULL when out of memory while defining "fp"
    if (fp->uf_arg_types != NULL)
	for (int i = 0; i < fp->uf_args.ga_len; i++)
	    if (resolve_generic_obj_type(fp->uf_arg_types[i]) == FAIL)
		return FAIL;
    if (resolve_generic_obj_type(fp->uf_va_type) == FAIL
	    || resolve_generic_obj_type(fp->uf_ret_type) == FAIL
	    || resolve_generic_obj_type(fp->uf_func_type) == FAIL)
	return FAIL;
    return OK;
}

/*
 * Look up the concrete class of the generic class "cl" for the type arguments
 * in "gatab".  The key is built in "gkey_gap" and "*typeslen" is set, see
 * generic_args_key().  Returns NULL if not found.
 */
    static class_T *
generic_lookup_class(
    class_T		*cl,
    generic_args_tab_T	*gatab,
    garray_T		*gkey_gap,
    size_t		*typeslen)
{
    hashitem_T	*hi = generic_args_lookup(&cl->class_generic_table,
						    gatab, gkey_gap, typeslen);

    // A previous failed attempt is not used, it is created again.
    if (hi == NULL || HI2GCITEM(hi)->gci_invalid)
	return NULL;
    return HI2GCITEM(hi)->gci_cl;
}

// Maximum nesting of generic classes created while creating a generic class.
#define MAX_GENERIC_CLASS_DEPTH	    100

/*
 * Check the number of type arguments in "gatab" for the generic class "cl".
 * Returns OK if it is correct, otherwise gives an error and returns FAIL.
 */
    int
generic_class_check_args(class_T *cl, generic_args_tab_T *gatab)
{
    char	*emsg = NULL;

    if (gatab == NULL || gatab->gat_args.ga_len == 0)
	emsg = e_generic_class_missing_type_args_str;
    else if (gatab->gat_args.ga_len < cl->class_generic_argcount)
	emsg = e_not_enough_types_for_generic_class_str;
    else if (gatab->gat_args.ga_len > cl->class_generic_argcount)
	emsg = e_too_many_types_for_generic_class_str;

    if (emsg != NULL)
    {
	semsg(_(emsg), cl->class_name.string);
	return FAIL;
    }

    return OK;
}

/*
 * Get the concrete class of the generic class "cl" for the type arguments in
 * "gatab", create it when it does not exist yet.  Returns NULL on failure,
 * an error was given then (except for memory allocation failure).
 */
    class_T *
generic_class_get(class_T *cl, generic_args_tab_T *gatab)
{
    static int	depth = 0;

    if (generic_class_check_args(cl, gatab) == FAIL
	    || check_type_args_depth(gatab->gat_depth) == FAIL)
	return NULL;

    // While the generic class is being defined its methods are not known yet
    // (e.g. when an initializer of the parent class uses it), a class created
    // from it would not be usable.
    if (cl->class_flags & CLASS_INCOMPLETE)
    {
	semsg(_(e_generic_class_str_not_completely_defined),
						    cl->class_name.string);
	return NULL;
    }

    garray_T gkey_ga;

    ga_init2(&gkey_ga, 1, 80);

    // Look up the class with specific types
    size_t	typeslen;
    class_T	*new_cl = generic_lookup_class(cl, gatab, &gkey_ga,
								    &typeslen);
    if (new_cl == NULL)
    {
	// generic class with these type arguments doesn't exist.
	// Create a new one.  Creating a class may create other classes used
	// in the types of the class, e.g. "Box<list<T>>" in "Box<T>".  Avoid
	// endless recursion.
	if (depth >= MAX_GENERIC_CLASS_DEPTH)
	    semsg(_(e_generic_class_str_nested_too_deep),
						    cl->class_name.string);
	else
	{
	    // Creating the class runs the class variable initializers, these
	    // may delete the generic class, e.g. by sourcing the script again.
	    // Keep a reference until done.  When a reference was dropped
	    // meanwhile the generic class was deleted, then the new class
	    // cannot be used.
	    int	refcount = cl->class_refcount;

	    ++cl->class_refcount;
	    ++depth;
	    new_cl = generic_class_add(cl, (char_u *)gkey_ga.ga_data,
							    typeslen, gatab);
	    --depth;
	    if (cl->class_refcount <= refcount)
	    {
		if (new_cl != NULL)
		    semsg(_(e_generic_class_str_deleted_while_creating_class),
							cl->class_name.string);
		new_cl = NULL;
	    }
	    class_unref(cl);
	}
    }
    ga_clear(&gkey_ga);

    return new_cl;
}

/*
 * Parse the type arguments at "arg" (e.g. "<number, string>") for the generic
 * class "cl" into "gatab".  "cctx" is used to find the type variables of the
 * function being compiled, may be NULL.
 * Parsing a type argument may source a script (e.g. an autoload import),
 * which may delete the generic class.  Therefore a reference to "cl" is
 * added, the caller must call class_unref(cl) when done, also on failure.
 * Returns a pointer to after the type arguments, or NULL and gives an error
 * message on failure.
 */
    char_u *
parse_generic_class_args(
    class_T		*cl,
    char_u		*arg,
    generic_args_tab_T	*gatab,
    cctx_T		*cctx)
{
    int		refcount = cl->class_refcount;
    char_u	*p;

    ++cl->class_refcount;
    p = parse_generic_type_args(cl->class_name.string, cl->class_name.length,
							    arg, gatab, cctx);
    if (p != NULL && cl->class_refcount <= refcount)
    {
	semsg(_(e_generic_class_str_deleted_while_creating_class),
							cl->class_name.string);
	return NULL;
    }
    return p;
}

/*
 * Find or create the concrete class of the generic class "cl" for the type
 * arguments at "*argp" (e.g. "<number, string>").  "cctx" is used to find the
 * type variables of the function being compiled, may be NULL.
 * Returns the concrete class and advances "*argp" to after the type arguments.
 * Returns NULL and gives an error message on failure.
 */
    class_T *
find_generic_class(class_T *cl, char_u **argp, cctx_T *cctx)
{
    generic_args_tab_T	gatab;
    char_u		*p;
    class_T		*new_cl = NULL;

    generic_args_table_init(&gatab);

    p = parse_generic_class_args(cl, *argp, &gatab, cctx);
    if (p != NULL)
    {
	new_cl = generic_class_get(cl, &gatab);
	if (new_cl != NULL)
	    *argp = p;
    }

    generic_args_table_clear(&gatab);
    class_unref(cl);

    return new_cl;
}

/*
 * Give an error for using the generic class "cl" without type arguments.
 * "p" points to after the class name, may be NULL.  When white space is
 * followed by "<" the error is for the white space.
 */
    void
emsg_generic_class_no_args(class_T *cl, char_u *p)
{
    if (p != NULL && VIM_ISWHITE(*p) && *skipwhite(p) == '<')
	semsg(_(e_no_white_space_allowed_before_str_str), "<", p);
    else
	semsg(_(e_generic_class_missing_type_args_str), cl->class_name.string);
}

/*
 * Return the class to use for class "cl" followed by "*argp".  For a generic
 * class the type arguments must follow, the concrete class is returned and
 * "*argp" is advanced to after them.  A class that is not generic is returned
 * when no type arguments follow.  "cctx" is used for the type variables of
 * the function being compiled, may be NULL.  Returns NULL and gives an error
 * message otherwise.
 */
    class_T *
eval_generic_class(
    class_T	*cl,
    char_u	**argp,
    cctx_T	*cctx)
{
    class_T	*new_cl = cl;

    if (IS_GENERIC_CLASS(cl))
    {
	if (**argp == '<')
	    new_cl = find_generic_class(cl, argp, cctx);
	else
	{
	    emsg_generic_class_no_args(cl, *argp);
	    return NULL;
	}
    }
    else if (**argp == '<')
    {
	semsg(_(e_not_a_generic_class_str), cl->class_name.string);
	return NULL;
    }

    return new_cl;
}

/*
 * Replace the class in the VAR_CLASS typval "tv" with the class to use for
 * it followed by "*argp", see eval_generic_class().  On failure "tv" is
 * cleared and FAIL is returned.
 */
    int
tv_eval_generic_class(typval_T *tv, char_u **argp)
{
    class_T *cl = eval_generic_class(tv->vval.v_class, argp, NULL);

    if (cl == NULL)
    {
	clear_tv(tv);
	tv->v_type = VAR_UNKNOWN;
	return FAIL;
    }
    if (cl != tv->vval.v_class)
	tv_set_class(tv, cl);
    return OK;
}

/*
 * Calls the object builtin method "name" with arguments "argv".  The value
 * returned by the builtin method is in "rettv".  Returns OK or FAIL.
 */
    static int
object_call_builtin_method(
    object_T		*obj,
    class_builtin_T	builtin_method,
    int			argc,
    typval_T		*argv,
    typval_T		*rettv)
{
    ufunc_T *uf;
    int	    midx;

    if (obj == NULL)
	return FAIL;

    uf = class_get_builtin_method(obj->obj_class, builtin_method, &midx);
    if (uf == NULL)
	return FAIL;

    funccall_T  *fc = create_funccal(uf, rettv);
    int		r;

    if (fc == NULL)
	return FAIL;

    ++obj->obj_refcount;

    r = call_def_function(uf, argc, argv, 0, NULL, obj, fc, rettv);

    remove_funccal();

    return r;
}

/*
 * Calls the object "empty()" method and returns the method return value.  In
 * case of an error, returns TRUE.
 */
    int
object_empty(object_T *obj)
{
    typval_T	rettv;

    if (object_call_builtin_method(obj, CLASS_BUILTIN_EMPTY, 0, NULL, &rettv)
								== FAIL)
	return TRUE;

    return tv_get_bool(&rettv);
}

/*
 * Use the object "len()" method to get an object length.  Returns 0 if the
 * method is not found or there is an error.
 */
    int
object_len(object_T *obj)
{
    typval_T	rettv;

    if (object_call_builtin_method(obj, CLASS_BUILTIN_LEN, 0, NULL, &rettv)
								== FAIL)
	return 0;

    return tv_to_number(&rettv);
}

/*
 * Return TRUE when two objects have exactly the same values.
 */
    int
object_equal(
	object_T *o1,
	object_T *o2,
	int	ic)	// ignore case for strings
{
    class_T *cl1, *cl2;

    if (o1 == o2)
	return TRUE;
    if (o1 == NULL || o2 == NULL)
	return FALSE;

    cl1 = o1->obj_class;
    cl2 = o2->obj_class;

    if (cl1 != cl2 || cl1 == NULL || cl2 == NULL)
	return FALSE;

    for (int i = 0; i < cl1->class_obj_member_count; ++i)
	if (!tv_equal((typval_T *)(o1 + 1) + i, (typval_T *)(o2 + 1) + i, ic))
	    return FALSE;

    return TRUE;
}

/*
 * Return a textual representation of object "obj".
 * "obj" must not be NULL.
 * May return NULL.
 */
    char_u *
object2string(
    object_T	*obj,
    char_u	*numbuf,
    int		copyID,
    int		echo_style,
    int		restore_copyID,
    int		composite_val)
{
    typval_T	rettv;

    if (object_call_builtin_method(obj, CLASS_BUILTIN_STRING, 0, NULL, &rettv)
								== OK
					&& rettv.vval.v_string != NULL)
	return rettv.vval.v_string;

    int		ok = OK;
    class_T	*cl = obj->obj_class;
    garray_T	ga;
    ga_init2(&ga, 1, 50);

    if (cl != NULL && IS_ENUM(cl))
    {
	GA_CONCAT_LITERAL(&ga, "enum ");
	ga_concat_len(&ga, cl->class_name.string, cl->class_name.length);
	char_u *enum_name = ((typval_T *)(obj + 1))->vval.v_string;
	GA_CONCAT_LITERAL(&ga, ".");
	ga_concat(&ga, enum_name);
    }
    else
    {
	GA_CONCAT_LITERAL(&ga, "object of ");
	if (cl == NULL)
	    GA_CONCAT_LITERAL(&ga, "[unknown]");
	else
	    ga_concat_len(&ga, cl->class_name.string, cl->class_name.length);
    }
    if (cl != NULL)
    {
	GA_CONCAT_LITERAL(&ga, " {");
	for (int i = 0; i < cl->class_obj_member_count; ++i)
	{
	    if (i > 0)
		GA_CONCAT_LITERAL(&ga, ", ");
	    ocmember_T *m = &cl->class_obj_members[i];
	    ga_concat_len(&ga, m->ocm_name.string, m->ocm_name.length);
	    GA_CONCAT_LITERAL(&ga, ": ");
	    char_u *tf = NULL;
	    char_u *s = echo_string_core((typval_T *)(obj + 1) + i,
					 &tf, numbuf, copyID, echo_style,
					 restore_copyID, composite_val);
	    if (s != NULL)
		ga_concat(&ga, s);
	    vim_free(tf);
	    if (s == NULL || did_echo_string_emsg)
	    {
		ok = FAIL;
		break;
	    }
	    line_breakcheck();
	}
	GA_CONCAT_LITERAL(&ga, "}");
    }
    if (ok == FAIL)
    {
	vim_free(ga.ga_data);
	return NULL;
    }
    ga_append(&ga, NUL);
    return (char_u *)ga.ga_data;
}

/*
 * Return TRUE when the class "cl", its base class or one of the implemented
 * interfaces matches the class "other_cl".
 */
    int
class_instance_of(class_T *cl, class_T *other_cl)
{
    if (cl == other_cl)
	return TRUE;

    // Recursively check the base classes.
    for (; cl != NULL; cl = cl->class_extends)
    {
	if (cl == other_cl)
	    return TRUE;
	// Check the implemented interfaces and the super interfaces
	for (int i = cl->class_interface_count - 1; i >= 0; --i)
	{
	    class_T	*intf = cl->class_interfaces_cl[i];
	    while (intf != NULL)
	    {
		if (intf == other_cl)
		    return TRUE;
		// check the super interfaces
		intf = intf->class_extends;
	    }
	}
    }

    return FALSE;
}

/*
 * "instanceof(object, classinfo, ...)" function
 */
    void
f_instanceof(typval_T *argvars, typval_T *rettv)
{
    typval_T	*object_tv = &argvars[0];
    typval_T	*classinfo_tv = &argvars[1];
    class_T	*c;

    rettv->vval.v_number = VVAL_FALSE;

    if (check_for_object_arg(argvars, 0) == FAIL
	    || check_for_class_or_typealias_args(argvars, 1) == FAIL)
	return;

    if (object_tv->vval.v_object == NULL)
    {
	if (classinfo_tv->vval.v_class == NULL)
	    // consider null_object as an instance of null_class
	    rettv->vval.v_number = VVAL_TRUE;
	return;
    }

    for (; classinfo_tv->v_type != VAR_UNKNOWN; ++classinfo_tv)
    {
	if (classinfo_tv->v_type == VAR_TYPEALIAS)
	    c = classinfo_tv->vval.v_typealias->ta_type->tt_class;
	else
	    c = classinfo_tv->vval.v_class;

	if (class_instance_of(object_tv->vval.v_object->obj_class, c))
	{
	    rettv->vval.v_number = VVAL_TRUE;
	    return;
	}
    }
}

#endif // FEAT_EVAL
