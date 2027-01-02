" Test Vim9 generic function

import './util/vim9.vim' as v9

" Test for defining a generic function
def Test_generic_func_definition()
  var lines =<< trim END
    vim9script
    def Fn<A, B>(x: A, y: B): A
      return x
    enddef
    defcompile
  END
  v9.CheckSourceSuccess(lines)

  lines =<< trim END
    vim9script
    def Fn<t>()
    enddef
    defcompile
  END
  v9.CheckSourceFailure(lines, 'E1552: Type variable name must start with an uppercase letter: t>()', 2)

  lines =<< trim END
    vim9script
    def Fn<>()
    enddef
    defcompile
  END
  v9.CheckSourceFailure(lines, "E1555: Empty type list specified for generic '<SNR>", 2)

  lines =<< trim END
    vim9script
    def Fn<T, >()
    enddef
    defcompile
  END
  v9.CheckSourceFailure(lines, 'E1008: Missing <type> after  >()', 2)

  lines =<< trim END
    vim9script
    def Fn<,>()
    enddef
    defcompile
  END
  v9.CheckSourceFailure(lines, 'E1008: Missing <type> after <,>(', 2)

  lines =<< trim END
    vim9script
    def Fn<T()
    enddef
    defcompile
  END
  v9.CheckSourceFailure(lines, 'E1553: Missing comma after type in generic: T()', 2)

  lines =<< trim END
    vim9script
    def Fn<T, ()
    enddef
    defcompile
  END
  v9.CheckSourceFailure(lines, 'E1008: Missing <type> after  ()', 2)

  # Use a multi-character generic type name
  lines =<< trim END
    vim9script
    def Fn<MyType1, My_Type2>(a: MyType1, b: My_Type2): My_Type2
      var x: MyType1
      var y: My_Type2
      return b
    enddef
    assert_equal([1, 2], Fn<string, list<number>>('a', [1, 2]))
  END
  v9.CheckSourceSuccess(lines)

  # Use a generic type name starting with a lower case letter
  lines =<< trim END
    vim9script
    def Fn<mytype>()
    enddef
    defcompile
  END
  v9.CheckSourceFailure(lines, 'E1552: Type variable name must start with an uppercase letter: mytype>()', 2)

  # Use a non-alphanumeric character in the generic type name
  lines =<< trim END
    vim9script
    def Fn<My-type>()
    enddef
    defcompile
  END
  v9.CheckSourceFailure(lines, 'E1553: Missing comma after type in generic: My-type>()', 2)

  # Use an existing type name as the generic type name
  lines =<< trim END
    vim9script
    type FooBar = number
    def Fn<FooBar>()
    enddef
    defcompile
  END
  v9.CheckSourceFailure(lines, 'E1041: Redefining script item: "FooBar"', 3)

  # Use a very long type name
  lines =<< trim END
    vim9script
    def Fn<XXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXX>()
    enddef
    defcompile
  END
  v9.CheckSourceSuccess(lines)

  # Use a function name as the generic type name
  lines =<< trim END
    vim9script
    def MyFunc()
    enddef
    def Fn<MyFunc>()
    enddef
    defcompile
  END
  v9.CheckSourceFailure(lines, 'E1041: Redefining script item: "MyFunc"', 4)
enddef

" Test for white space error when defining a generic function
def Test_generic_func_definition_whitespace_error()
  var lines =<< trim END
    vim9script
    def Fn <A>()
    enddef
    defcompile
  END
  v9.CheckSourceFailure(lines, "E1068: No white space allowed before '<': <A>()", 2)

  lines =<< trim END
    vim9script
    def Fn<A> ()
    enddef
    defcompile
  END
  v9.CheckSourceFailure(lines, "E1068: No white space allowed before '(':  (", 2)

  lines =<< trim END
    vim9script
    def Fn< A>()
    enddef
    defcompile
  END
  v9.CheckSourceFailure(lines, "E1202: No white space allowed after '<': < A>()", 2)

  lines =<< trim END
    vim9script
    def Fn<A >()
    enddef
    defcompile
  END
  v9.CheckSourceFailure(lines, "E1202: No white space allowed after 'A': A >()", 2)

  lines =<< trim END
    vim9script
    def Fn<A,>()
    enddef
    defcompile
  END
  v9.CheckSourceFailure(lines, "E1069: White space required after ',': ,>()", 2)

  lines =<< trim END
    vim9script
    def Fn<A, >()
    enddef
    defcompile
  END
  v9.CheckSourceFailure(lines, "E1008: Missing <type> after  >()", 2)

  lines =<< trim END
    vim9script
    def Fn<, A>()
    enddef
    defcompile
  END
  v9.CheckSourceFailure(lines, "E1008: Missing <type> after <, A>()", 2)

  lines =<< trim END
    vim9script
    def Fn<,A>()
    enddef
    defcompile
  END
  v9.CheckSourceFailure(lines, "E1008: Missing <type> after <,A>()", 2)

  lines =<< trim END
    vim9script
    def Fn< , A>()
    enddef
    defcompile
  END
  v9.CheckSourceFailure(lines, "E1202: No white space allowed after '<': < , A>()", 2)

  lines =<< trim END
    vim9script
    def Fn<A,B>()
    enddef
    defcompile
  END
  v9.CheckSourceFailure(lines, "E1069: White space required after ',': ,B>(", 2)

  lines =<< trim END
    vim9script
    def Fn<A , B>()
    enddef
    defcompile
  END
  v9.CheckSourceFailure(lines, "E1202: No white space allowed after 'A': A , B>()", 2)

  lines =<< trim END
    vim9script
    def Fn<A, B >()
    enddef
    defcompile
  END
  v9.CheckSourceFailure(lines, "E1202: No white space allowed after 'B': B >()", 2)

  lines =<< trim END
    vim9script
    def Fn<MyType , FooBar>()
    enddef
    defcompile
  END
  v9.CheckSourceFailure(lines, "E1202: No white space allowed after 'MyType': MyType , FooBar>()", 2)
enddef

" Test for invoking a generic function
def Test_generic_func_invoke()
  var lines =<< trim END
    vim9script
    def Fn<T>()
    enddef
    Fn<number, number>()
  END
  v9.CheckSourceFailure(lines, 'E1556: Too many types specified for generic function', 4)

  lines =<< trim END
    vim9script
    def Fn<A, B>()
    enddef
    Fn<number>()
  END
  v9.CheckSourceFailure(lines, 'E1557: Not enough types specified for generic function', 4)

  lines =<< trim END
    vim9script
    def Fn<A>()
    enddef
    Fn<>()
  END
  v9.CheckSourceFailure(lines, "E1555: Empty type list specified for generic '<>()'", 4)

  lines =<< trim END
    vim9script
    def Fn<A>()
    enddef
    Fn<>
  END
  v9.CheckSourceFailure(lines, "E1555: Empty type list specified for generic '<>'", 4)

  lines =<< trim END
    vim9script
    def Fn<A>()
    enddef
    Fn()
  END
  v9.CheckSourceFailure(lines, 'E1559: Type arguments missing for generic function', 4)

  lines =<< trim END
    vim9script
    def Fn<A>()
    enddef
    Fn<
  END
  v9.CheckSourceFailure(lines, "E1554: Missing '>' in generic: <", 4)

  lines =<< trim END
    vim9script
    def Fn<A>()
    enddef
    Fn<()
  END
  v9.CheckSourceFailure(lines, "E1008: Missing <type> after <", 4)

  lines =<< trim END
    vim9script
    def Fn<A>()
    enddef
    Fn<number>
  END
  v9.CheckSourceFailure(lines, 'E492: Not an editor command: Fn<number>', 4)

  lines =<< trim END
    vim9script
    def Fn<A>()
    enddef
    Fn<number>(
  END
  v9.CheckSourceFailure(lines, 'E116: Invalid arguments for function Fn<number>(', 4)

  lines =<< trim END
    vim9script
    def Fn<A>()
    enddef
    Fn <number>()
  END
  v9.CheckSourceFailure(lines, 'E492: Not an editor command: Fn <number>()', 4)

  lines =<< trim END
    vim9script
    def Fn<T>()
    enddef
    Fn<number, >()
  END
  v9.CheckSourceFailure(lines, 'E1008: Missing <type> after <number, >()', 4)

  lines =<< trim END
    vim9script
    def Fn<T, X>()
    enddef
    Fn<number, abc>()
  END
  v9.CheckSourceFailure(lines, 'E1010: Type not recognized: abc', 4)

  lines =<< trim END
    vim9script
    def Fn<T>()
    enddef
    Fn<number string>()
  END
  v9.CheckSourceFailure(lines, "E1202: No white space allowed after 'number': <number", 4)

  # Error when compiling a generic function
  lines =<< trim END
    vim9script
    def Fn<A, B>()
      xxx
    enddef
    Fn<number, string>()
  END
  v9.CheckSourceFailure(lines, 'E476: Invalid command: xxx', 1)
enddef

" Test for whitespace error when invoking a generic function
def Test_generic_func_invoke_whitespace_error()
  var lines =<< trim END
    vim9script
    def Fn<A>()
    enddef
    Fn< number>()
  END
  v9.CheckSourceFailure(lines, "E1202: No white space allowed after '<': < number>()", 4)

  lines =<< trim END
    vim9script
    def Fn<A>()
    enddef
    Fn<number >()
  END
  v9.CheckSourceFailure(lines, "E1202: No white space allowed after 'number': <number", 4)

  lines =<< trim END
    vim9script
    def Fn<A>()
    enddef
    Fn<number,>()
  END
  v9.CheckSourceFailure(lines, "E1069: White space required after ',': <number,>()", 4)

  lines =<< trim END
    vim9script
    def Fn<A>()
    enddef
    Fn<number, >()
  END
  v9.CheckSourceFailure(lines, "E1008: Missing <type> after <number, >()", 4)

  lines =<< trim END
    vim9script
    def Fn<A, B>()
    enddef
    Fn<number,string>()
  END
  v9.CheckSourceFailure(lines, "E1069: White space required after ',': <number,string>()", 4)

  lines =<< trim END
    vim9script
    def Fn<A>()
    enddef
    Fn<number> ()
  END
  v9.CheckSourceFailure(lines, "E1202: No white space allowed after '>': <number> ()", 4)

  # the same errors in skipped code
  lines =<< trim END
    vim9script
    def Fn<A>(): number
      return 1
    enddef
    var x = false && Fn<number, >
  END
  v9.CheckSourceFailure(lines, 'E1008: Missing <type> after <number, >', 5)

  lines =<< trim END
    vim9script
    def Fn<A>(): number
      return 1
    enddef
    def F()
      var x = false ? Fn<list<list< number>>>() : 0
      var y = false ? Fn<tuple<number>>() : 0
    enddef
    defcompile F
  END
  v9.CheckSourceSuccess(lines)
enddef

" Test for typename() of a value with a type variable type
def Test_generic_func_typename()
  var lines =<< trim END
    vim9script

    def Foo(a: list<string>, b: dict<number>): list<blob>
      return []
    enddef

    def Fn<T>(x: T, s: string)
      assert_equal(s, typename(x))
    enddef

    Fn<bool>(true, 'bool')
    Fn<number>(10, 'number')
    Fn<float>(3.4, 'float')
    Fn<string>('abc', 'string')
    Fn<blob>(0z1020, 'blob')
    Fn<list<list<blob>>>([[0z10, 0z20], [0z30]], 'list<list<blob>>')
    Fn<tuple<number, string>>((1, 'abc'), 'tuple<number, string>')
    Fn<dict<string>>({a: 'a', b: 'b'}, 'dict<string>')
    if has('job')
      Fn<job>(test_null_job(), 'job')
    endif
    if has('channel')
      Fn<channel>(test_null_channel(), 'channel')
    endif
    Fn<func>(function('Foo'), 'func(list<string>, dict<number>): list<blob>')
  END
  v9.CheckSourceSuccess(lines)
enddef

def Test_generic_func_single_arg()
  var lines =<< trim END
    vim9script

    def Fn<A>(x: A): number
      return len(x)
    enddef

    assert_equal(3, Fn<list<number>>([1, 2, 3]))
    assert_equal(2, Fn<dict<number>>({a: 1, b: 2}))
    assert_equal(1, Fn<blob>(0z10))
  END
  v9.CheckSourceSuccess(lines)
enddef

" Test for using a generic type as the type of a function argument
def Test_generic_func_arg_type()
  var lines =<< trim END
    vim9script

    def F1<A>(x: list<A>): list<A>
      return x
    enddef

    def F2<B>(y: tuple<...list<B>>): tuple<...list<B>>
      return y
    enddef

    def F3<C>(z: dict<C>): dict<C>
      return z
    enddef

    assert_equal(['a', 'b'], F1<string>(['a', 'b']))
    assert_equal((8, 9), F2<number>((8, 9)))
    assert_equal({a: 0z10, b: 0z20}, F3<blob>({a: 0z10, b: 0z20}))
  END
  v9.CheckSourceSuccess(lines)
enddef

" Test for using a tuple type for a generic function argument
def Test_generic_func_tuple_arg_type()
  var lines =<< trim END
    vim9script

    def Fn<T>(x: tuple<T, T>): tuple<T, T>
      return x
    enddef
    assert_equal((1, 2), Fn<number>((1, 2)))
    assert_equal(('a', 'b'), Fn<string>(('a', 'b')))
  END
  v9.CheckSourceSuccess(lines)

  lines =<< trim END
    vim9script

    def Fn<A, B>(x: tuple<A, ...list<B>>): tuple<A, ...list<B>>
      return x
    enddef
    assert_equal(('a', 1, 2), Fn<string, number>(('a', 1, 2)))
    assert_equal((3, 'a', 'b'), Fn<number, string>((3, 'a', 'b')))
  END
  v9.CheckSourceSuccess(lines)
enddef

" Test for using a generic type as the return type
def Test_generic_func_ret_type()
  var lines =<< trim END
    vim9script

    def Fn<A>(x: A): A
      return x
    enddef

    assert_equal([1], Fn<list<number>>([1]))
    assert_equal({a: 1}, Fn<dict<number>>({a: 1}))
    assert_equal((1,), Fn<tuple<number>>((1,)))
    assert_equal(0z10, Fn<blob>(0z10))
  END
  v9.CheckSourceSuccess(lines)

  # Using the generic type as the member of the List return value
  lines =<< trim END
    vim9script

    def Fn<A>(x: A): list<A>
      return [x]
    enddef

    assert_equal([1], Fn<number>(1))
    assert_equal(['abc'], Fn<string>('abc'))
  END
  v9.CheckSourceSuccess(lines)

  # Using the generic type as the member of the Dict return value
  lines =<< trim END
    vim9script

    def Fn<A>(x: A): dict<A>
      return {v: x}
    enddef

    assert_equal({v: 1}, Fn<number>(1))
    assert_equal({v: 'abc'}, Fn<string>('abc'))
  END
  v9.CheckSourceSuccess(lines)
enddef

def Test_generic_func_varargs()
  var lines =<< trim END
    vim9script

    def Fn<A>(...x: list<list<A>>): list<list<A>>
      return x
    enddef

    assert_equal([[1], [2], [3]], Fn<number>([1], [2], [3]))
    assert_equal([['a'], ['b'], ['c']], Fn<string>(['a'], ['b'], ['c']))
    assert_equal('func(...list<list<number>>): list<list<number>>',
                 typename(Fn<number>))
  END
  v9.CheckSourceSuccess(lines)

  # The varargs type is used in the function type
  lines =<< trim END
    vim9script
    def Fn<A>(...x: list<A>)
    enddef
    var F: func(...list<string>) = Fn<number>
  END
  v9.CheckSourceFailure(lines, 'E1012: Type mismatch; expected func(...list<string>) but got func(...list<number>)', 4)
enddef

" Test for using func type as a generic function argument type
def Test_generic_func_type_as_argument()
  var lines =<< trim END
    vim9script

    def Fn<A, B, C>(Foo: func(A, B): C): string
        return typename(Foo)
    enddef

    def F1(a: number, b: string): blob
        return 0z10
    enddef

    def F2(a: float, b: blob): string
        return 'abc'
    enddef

    assert_equal('func(number, string): blob', Fn<number, string, blob>(F1))
    assert_equal('func(float, blob): string', Fn<float, blob, string>(F2))
  END
  v9.CheckSourceSuccess(lines)
enddef

" Test for calling a generic function from itself with other type arguments
def Test_generic_nested_call()
  var lines =<< trim END
    vim9script

    def Fn<A>(n: number, x: A): A
      if n
        return x
      endif

      assert_equal('abc', Fn<string>(1, 'abc'))

      return x
    enddef

    assert_equal(10, Fn<number>(0, 10))
  END
  v9.CheckSourceSuccess(lines)
enddef

def Test_generic_failure_in_def_function()
  var lines =<< trim END
    vim9script

    def Fn<T>()
    enddef

    def Foo()
      Fn<abc>()
    enddef
    defcompile
  END
  v9.CheckSourceFailure(lines, 'E1010: Type not recognized: abc', 1)

  lines =<< trim END
    vim9script

    def Foo()
      Fn<abc>()
    enddef
    defcompile
  END
  v9.CheckSourceFailure(lines, 'E1010: Type not recognized: abc', 1)

  lines =<< trim END
    vim9script

    def Fn<T>()
    enddef

    def Foo()
      Fn<number, string>()
    enddef
    defcompile
  END
  v9.CheckSourceFailure(lines, 'E1556: Too many types specified for generic function', 1)

  lines =<< trim END
    vim9script

    def Fn<A, B>()
    enddef

    def Foo()
      Fn<number>()
    enddef
    defcompile
  END
  v9.CheckSourceFailure(lines, 'E1557: Not enough types specified for generic function', 1)

  lines =<< trim END
    vim9script

    def Fn<T>()
    enddef

    def Foo()
      Fn<>()
    enddef
    defcompile
  END
  v9.CheckSourceFailure(lines, "E1555: Empty type list specified for generic '<>()'", 1)

  lines =<< trim END
    vim9script

    def Fn<A, B>(x: A, y: B)
    enddef

    def Foo()
      Fn(10, 'abc')
    enddef
    defcompile
  END
  v9.CheckSourceFailure(lines, 'E1559: Type arguments missing for generic function', 1)

  lines =<< trim END
    vim9script

    def Fn(x: number)
    enddef

    def Foo()
      Fn<number>(10)
    enddef
    defcompile
  END
  v9.CheckSourceFailure(lines, 'E1560: Not a generic function: <SNR>', 1)

  lines =<< trim END
    vim9script

    def Fn<A, B>(x: A, y: B)
    enddef

    def Foo()
      Fn<number, string>(10)
    enddef
    defcompile
  END
  v9.CheckSourceFailure(lines, 'E119: Not enough arguments for function: <SNR>', 1)

  lines =<< trim END
    vim9script

    def Fn<T>()
    enddef

    def Foo()
      Fn<number, >()
    enddef
    defcompile
  END
  v9.CheckSourceFailure(lines, 'E1008: Missing <type> after <number, >()', 1)

  lines =<< trim END
    vim9script

    def Fn<T, X>()
    enddef

    def Foo()
      Fn<number, abc>()
    enddef
    defcompile
  END
  v9.CheckSourceFailure(lines, 'E1010: Type not recognized: abc', 1)

  lines =<< trim END
    vim9script

    def Fn<T>()
    enddef

    def Foo()
      Fn<number string>()
    enddef
    defcompile
  END
  v9.CheckSourceFailure(lines, "E1202: No white space allowed after 'number': <number", 1)
enddef

" Test for using function() to get a generic funcref
def Test_get_generic_funcref_using_function()
  var lines =<< trim END
    vim9script
    def Fn<A>(x: A): A
      return x
    enddef
    var Fx = function(Fn<list<number>>)
    assert_equal([1], Fx([1]))
  END
  v9.CheckSourceSuccess(lines)

  # Get a generic funcref without specifying any type arguments
  lines =<< trim END
    vim9script
    def Fn<A>()
    enddef
    var Fx = function(Fn)
    Fx()
  END
  v9.CheckSourceFailure(lines, 'E1559: Type arguments missing for generic function', 5)

  # Get a generic funcref specifying additional type arguments
  lines =<< trim END
    vim9script
    def Fn<A>()
    enddef
    var Fx = function(Fn<number, string>)
  END
  v9.CheckSourceFailure(lines, 'E1556: Too many types specified for generic function', 4)

  # Get a generic funcref specifying less type arguments
  lines =<< trim END
    vim9script
    def Fn<A, B>()
    enddef
    var Fx = function(Fn<string>)
  END
  v9.CheckSourceFailure(lines, 'E1557: Not enough types specified for generic function', 4)

  # Get a generic funcref specifying non-existing type
  lines =<< trim END
    vim9script
    def Fn<A>()
    enddef
    var Fx = function(Fn<foobar>)
  END
  v9.CheckSourceFailure(lines, 'E1010: Type not recognized: foobar', 4)

  # Get a generic funcref specifying an empty type argument list
  lines =<< trim END
    vim9script
    def Fn<A>()
    enddef
    var Fx = function(Fn<>)
  END
  v9.CheckSourceFailure(lines, "E1555: Empty type list specified for generic '<>)'", 4)

  # Get a generic funcref specifying only the opening bracket after name
  lines =<< trim END
    vim9script
    def Fn<A>()
    enddef
    var Fx = function(Fn<)
  END
  v9.CheckSourceFailure(lines, 'E1008: Missing <type> after <', 4)

  # Get a generic funcref specifying only the opening bracket and type
  lines =<< trim END
    vim9script
    def Fn<A>()
    enddef
    var Fx = function(Fn<number)
  END
  v9.CheckSourceFailure(lines, 'E1553: Missing comma after type in generic: <number)', 4)

  # Get a generic funcref without specifying a type after comma
  lines =<< trim END
    vim9script
    def Fn<A>()
    enddef
    var Fx = function(Fn<number,)
  END
  v9.CheckSourceFailure(lines, "E1069: White space required after ',': <number,)", 4)

  # Get a funcref to a regular function as a generic function
  lines =<< trim END
    vim9script
    def Fn()
    enddef
    var Fx = function(Fn<number>)
  END
  v9.CheckSourceFailure(lines, 'E1560: Not a generic function: Fn', 4)

  # Call a generic funcref using a different argument type
  lines =<< trim END
    vim9script
    def Fn<T>(t: T)
    enddef
    var Fx = function(Fn<string>)
    Fx(10)
  END
  v9.CheckSourceFailure(lines, 'E1013: Argument 1: type mismatch, expected string but got number', 5)

  # Assign a generic funcref return value to a variable of different type
  lines =<< trim END
    vim9script
    def Fn<T>(t: T): T
      return t
    enddef
    var Fx = function(Fn<string>)
    var x: number = Fx('abc')
  END
  v9.CheckSourceFailure(lines, 'E1012: Type mismatch; expected number but got string', 6)

  # Call a generic funcref specifying types
  lines =<< trim END
    vim9script
    def Fn<T>()
    enddef
    var Fx = function(Fn<string>)
    Fx<string>()
  END
  v9.CheckSourceFailure(lines, 'E15: Invalid expression: "Fx<string>()"', 5)

  # string() and the name of a generic funcref can be used to get it again
  lines =<< trim END
    vim9script
    def Fn<T>(x: T): T
      return x
    enddef
    var F = Fn<number>
    assert_equal(1, eval(string(F))(1))
    assert_equal(2, function(get(F, 'name'))(2))
    assert_equal('func(number): number', typename(eval(string(F))))
  END
  v9.CheckSourceSuccess(lines)
enddef

" Test for using function() with the name of a generic function in a string
def Test_generic_funcref_string()
  var lines =<< trim END
    vim9script

    def Fn<A>(x: A): A
      return x
    enddef

    var Fx = function('Fn<list<number>>')
    assert_equal([1], Fx([1]))
  END
  v9.CheckSourceSuccess(lines)

  # Get a generic funcref without specifying any type arguments
  lines =<< trim END
    vim9script
    def Fn<A>()
    enddef
    var Fx = function('Fn')
    Fx()
  END
  v9.CheckSourceFailure(lines, 'E1559: Type arguments missing for generic function', 5)

  # Get a generic funcref specifying additional type arguments
  lines =<< trim END
    vim9script
    def Fn<A>()
    enddef
    var Fx = function('Fn<number, string>')
  END
  v9.CheckSourceFailure(lines, 'E1556: Too many types specified for generic function', 4)

  # Get a generic funcref specifying less type arguments
  lines =<< trim END
    vim9script
    def Fn<A, B>()
    enddef
    var Fx = function('Fn<string>')
  END
  v9.CheckSourceFailure(lines, 'E1557: Not enough types specified for generic function', 4)

  # Get a generic funcref specifying non-existing type
  lines =<< trim END
    vim9script
    def Fn<A>()
    enddef
    var Fx = function('Fn<foobar>')
  END
  v9.CheckSourceFailure(lines, 'E1010: Type not recognized: foobar', 4)

  # Get a generic funcref specifying an empty type argument list
  lines =<< trim END
    vim9script
    def Fn<A>()
    enddef
    var Fx = function('Fn<>')
  END
  v9.CheckSourceFailure(lines, 'E1555: Empty type list specified for generic', 4)

  # Get a generic funcref specifying only the opening bracket after name
  lines =<< trim END
    vim9script
    def Fn<A>()
    enddef
    var Fx = function('Fn<')
  END
  v9.CheckSourceFailure(lines, "E1554: Missing '>' in generic: <", 4)

  # Get a generic funcref specifying only the opening bracket and type
  lines =<< trim END
    vim9script
    def Fn<A>()
    enddef
    var Fx = function('Fn<number')
  END
  v9.CheckSourceFailure(lines, "E1554: Missing '>' in generic: <number", 4)

  # Get a generic funcref without specifying a type after comma
  lines =<< trim END
    vim9script
    def Fn<A>()
    enddef
    var Fx = function('Fn<number,')
  END
  v9.CheckSourceFailure(lines, "E1554: Missing '>' in generic: <number,", 4)

  # Get a funcref to a regular function as a generic function
  lines =<< trim END
    vim9script
    def Fn()
    enddef
    var Fx = function('Fn<number>')
    Fx()
  END
  v9.CheckSourceFailure(lines, 'E1560: Not a generic function:', 5)

  lines =<< trim END
    vim9script
    def Fn<A>()
    enddef
    var Fx = function('Fn')
    Fx<string>()
  END
  v9.CheckSourceFailure(lines, 'E1559: Type arguments missing for generic function', 5)

  lines =<< trim END
    vim9script
    def Fn<A>()
    enddef
    var Fx = function('Fn')
    Fx<>()
  END
  v9.CheckSourceFailure(lines, "E1555: Empty type list specified for generic '<>()'", 5)

  lines =<< trim END
    vim9script
    def Fn<A>()
    enddef
    var Fx = function('Fn')
    Fx<number, string>()
  END
  v9.CheckSourceFailure(lines, 'E1559: Type arguments missing for generic function', 5)

  lines =<< trim END
    vim9script
    def Fn<A, B>()
    enddef
    var Fx = function('Fn')
    Fx<string>()
  END
  v9.CheckSourceFailure(lines, 'E1559: Type arguments missing for generic function', 5)

  lines =<< trim END
    vim9script
    def Fn<A>()
    enddef
    var Fx = function('Fn')
    Fx()
  END
  v9.CheckSourceFailure(lines, 'E1559: Type arguments missing for generic function', 5)
enddef

" Test for calling a generic funcref from another function
def Test_generic_funcref_string_from_another_function()
  var lines =<< trim END
    vim9script

    def Fn<A>(x: A): A
      return x
    enddef

    def Foo()
      var Fx = function('Fn<list<number>>')
      assert_equal([1], Fx([1]))
    enddef
    Foo()
  END
  v9.CheckSourceSuccess(lines)

  # Get a generic funcref without specifying any type arguments
  lines =<< trim END
    vim9script
    def Fn<A>()
    enddef
    def Foo()
      var Fx = function('Fn')
      Fx()
    enddef
    Foo()
  END
  v9.CheckSourceFailure(lines, 'E1559: Type arguments missing for generic function', 2)

  # Get a generic funcref specifying additional type arguments
  lines =<< trim END
    vim9script
    def Fn<A>()
    enddef
    def Foo()
      var Fx = function('Fn<number, string>')
      Fx()
    enddef
    Foo()
  END
  v9.CheckSourceFailure(lines, 'E1556: Too many types specified for generic function', 2)

  # Get a generic funcref specifying less type arguments
  lines =<< trim END
    vim9script
    def Fn<A, B>()
    enddef
    def Foo()
      var Fx = function('Fn<string>')
      Fx()
    enddef
    Foo()
  END
  v9.CheckSourceFailure(lines, 'E1557: Not enough types specified for generic function', 2)

  # Get a generic funcref specifying an empty type argument list
  lines =<< trim END
    vim9script
    def Fn<A>()
    enddef
    def Foo()
      var Fx = function('Fn<>')
    enddef
    Foo()
  END
  v9.CheckSourceFailure(lines, 'E1555: Empty type list specified for generic', 1)

  # Get a generic funcref specifying only the opening bracket after name
  lines =<< trim END
    vim9script
    def Fn<A>()
    enddef
    def Foo()
      var Fx = function('Fn<')
    enddef
    Foo()
  END
  v9.CheckSourceFailure(lines, "E1554: Missing '>' in generic: <", 1)

  # Get a generic funcref specifying only the opening bracket and type
  lines =<< trim END
    vim9script
    def Fn<A>()
    enddef
    def Foo()
      var Fx = function('Fn<number')
    enddef
    Foo()
  END
  v9.CheckSourceFailure(lines, "E1554: Missing '>' in generic: <number", 1)

  # Get a generic funcref without specifying a type after comma
  lines =<< trim END
    vim9script
    def Fn<A>()
    enddef
    def Foo()
      var Fx = function('Fn<number,')
    enddef
    Foo()
  END
  v9.CheckSourceFailure(lines, "E1554: Missing '>' in generic: <number,", 1)

  # Get a funcref to a regular function as a generic function
  lines =<< trim END
    vim9script
    def Fn()
    enddef
    def Foo()
      var Fx = function('Fn<number>')
      Fx()
    enddef
    Foo()
  END
  v9.CheckSourceFailure(lines, 'E1560: Not a generic function:', 2)

  lines =<< trim END
    vim9script
    def Fn<A>(x: A): A
      return x
    enddef
    def Foo()
      var Fx = function('Fn')
      Fx()
    enddef
    Foo()
  END
  v9.CheckSourceFailure(lines, 'E1559: Type arguments missing for generic function', 2)

  lines =<< trim END
    vim9script
    def Fn<A>()
    enddef
    def Foo()
      var Fx = function('Fn')
      Fx<>()
    enddef
    Foo()
  END
  v9.CheckSourceFailure(lines, 'E1555: Empty type list specified for generic', 2)

  lines =<< trim END
    vim9script
    def Fn<A>()
    enddef
    def Foo()
      var Fx = function('Fn')
      Fx<number>()
    enddef
    Foo()
  END
  v9.CheckSourceFailure(lines, 'E1559: Type arguments missing for generic function', 2)

  lines =<< trim END
    vim9script
    def Fn<A>()
    enddef
    def Foo()
      var Fx = function('Fn')
      Fx()
    enddef
    Foo()
  END
  v9.CheckSourceFailure(lines, 'E1559: Type arguments missing for generic function', 2)
enddef

" A funcref to a generic function instance stays valid when the generic
" function is deleted.  Using freed memory is only detected with ASan.
def Test_generic_funcref_after_delete()
  var lines =<< trim END
    vim9script
    def g:GenDel<T>(x: T): T
      return x
    enddef
    var F = funcref('g:GenDel<number>')
    delfunction g:GenDel
    assert_equal(3, F(3))

    def g:OuterDel(): func
      def Inner<T>(x: T): T
        return x
      enddef
      return Inner<string>
    enddef
    var G = g:OuterDel()
    delfunction g:OuterDel
    assert_equal('a', G('a'))
  END
  v9.CheckSourceSuccess(lines)
enddef

def Test_generic_obj_method()
  var lines =<< trim END
    vim9script

    class A
      def Fn<X>(t: X): X
        var n: X = t
        return n
      enddef
    endclass

    var a = A.new()
    assert_equal(['a', 'b'], a.Fn<list<string>>(['a', 'b']))
  END
  v9.CheckSourceSuccess(lines)

  lines =<< trim END
    vim9script

    class A
      def Fn<>()
      enddef
    endclass
    defcompile
  END
  v9.CheckSourceFailure(lines, "E1555: Empty type list specified for generic 'Fn'", 4)

  lines =<< trim END
    vim9script

    class A
      def Fn<,>()
      enddef
    endclass
    defcompile
  END
  v9.CheckSourceFailure(lines, "E1008: Missing <type> after <,>()", 4)

  lines =<< trim END
    vim9script

    class A
      def Fn<T>()
      enddef
    endclass
    var a = A.new()
    a.Fn<>()
  END
  v9.CheckSourceFailureList(lines, ["E1555: Empty type list specified for generic 'Fn'"])

  lines =<< trim END
    vim9script

    class A
      def Fn<T>()
      enddef
    endclass
    var a = A.new()
    a.Fn<number, string>()
  END
  v9.CheckSourceFailure(lines, "E1556: Too many types specified for generic function 'Fn'", 8)

  lines =<< trim END
    vim9script

    class A
      def Fn<X, Y>()
      enddef
    endclass
    var a = A.new()
    a.Fn<string>()
  END
  v9.CheckSourceFailure(lines, "E1557: Not enough types specified for generic function 'Fn'", 8)

  lines =<< trim END
    vim9script

    class A
      def Fn<T>()
      enddef
    endclass
    var a = A.new()
    a.Fn()
  END
  v9.CheckSourceFailure(lines, "E1559: Type arguments missing for generic function 'Fn'", 8)

  lines =<< trim END
    vim9script

    class A
      def Fn()
      enddef
    endclass
    var a = A.new()
    a.Fn<number>()
  END
  v9.CheckSourceFailure(lines, 'E1560: Not a generic function: Fn', 8)
enddef

" Test for an error in the type arguments of a generic method called in a def
" function, the type arguments table must be freed
def Test_generic_method_type_args_error_in_def()
  var lines =<< trim END
    vim9script
    class A
      static var x = 1
      def Get<T>(v: T): T
        return v
      enddef
    endclass
    def Fn()
      echo A.x<number, string.x
    enddef
    defcompile Fn
  END
  v9.CheckSourceFailure(lines, 'E1553: Missing comma after type in generic: <number, string.x', 1)

  lines =<< trim END
    vim9script
    class A
      def Get<T>(v: T): T
        return v
      enddef
    endclass
    def Fn()
      var a = A.new()
      echo a.Get<number, >(1)
    enddef
    defcompile Fn
  END
  v9.CheckSourceFailure(lines, 'E1008: Missing <type> after <number, >(1)', 2)
enddef

" Test for calling a generic object method from a def function
def Test_generic_obj_method_call_from_another_method()
  var lines =<< trim END
    vim9script

    class A
      def Fn<X>(t: X): X
        var n: X = t
        return n
      enddef
    endclass

    def Foo()
      var a = A.new()
      assert_equal(['a', 'b'], a.Fn<list<string>>(['a', 'b']))
    enddef
    Foo()
  END
  v9.CheckSourceSuccess(lines)

  lines =<< trim END
    vim9script

    class A
      def Fn<T>()
      enddef
    endclass

    def Foo()
      var a = A.new()
      a.Fn<>()
    enddef
    defcompile
  END
  v9.CheckSourceFailureList(lines, ["E1555: Empty type list specified for generic 'Fn'"])

  lines =<< trim END
    vim9script

    class A
      def Fn<T>()
      enddef
    endclass

    def Foo()
      var a = A.new()
      a.Fn<number, string>()
    enddef
    defcompile
  END
  v9.CheckSourceFailure(lines, "E1556: Too many types specified for generic function 'Fn'", 2)

  lines =<< trim END
    vim9script

    class A
      def Fn<X, Y>()
      enddef
    endclass

    def Foo()
      var a = A.new()
      a.Fn<string>()
    enddef
    defcompile
  END
  v9.CheckSourceFailure(lines, "E1557: Not enough types specified for generic function 'Fn'", 2)

  lines =<< trim END
    vim9script

    class A
      def Fn<T>()
      enddef
    endclass

    def Foo()
      var a = A.new()
      a.Fn()
    enddef
    defcompile
  END
  v9.CheckSourceFailure(lines, "E1559: Type arguments missing for generic function 'Fn'", 2)

  lines =<< trim END
    vim9script

    class A
      def Fn()
      enddef
    endclass

    def Foo()
      var a = A.new()
      a.Fn<number>()
    enddef
    defcompile
  END
  v9.CheckSourceFailure(lines, 'E1560: Not a generic function: Fn', 2)

  # Try calling a non-existing generic object method
  lines =<< trim END
    vim9script

    class A
    endclass

    def Foo()
      var a = A.new()
      a.Bar<number, string>()
    enddef
    defcompile
  END
  v9.CheckSourceFailure(lines, 'E1325: Method "Bar" not found in class "A"', 2)

  # Error in compiling generic object method arguments
  lines =<< trim END
    vim9script

    class A
      def Fn<T, X>(x: number, y: number)
      enddef
    endclass

    def Foo()
      var a = A.new()
      a.Fn<number, string>(10,)
    enddef
    defcompile
  END
  v9.CheckSourceFailure(lines, "E1069: White space required after ',': ,)", 2)

  # Try calling a super abstract method from a child class
  lines =<< trim END
    vim9script

    abstract class A
      abstract def F1()
    endclass

    class B extends A
      def F1()
      enddef
      def Foo()
        super.F1<number, string>()
      enddef
    endclass
    defcompile
  END
  v9.CheckSourceFailure(lines, 'E1431: Abstract method "F1" in class "A" cannot be accessed directly', 1)

  # Try calling a protected method in a class
  lines =<< trim END
    vim9script

    class A
      def _Foo()
      enddef
    endclass

    def Bar()
      var a = A.new()
      a._Foo<number, string>()
    enddef
    defcompile
  END
  v9.CheckSourceFailure(lines, 'E1366: Cannot access protected method: _Foo<number, string>()', 2)
enddef

def Test_generic_class_method()
  var lines =<< trim END
    vim9script

    class A
      static def Fn<X>(t: X): X
        var n: X = t
        return n
      enddef
    endclass

    assert_equal(['a', 'b'], A.Fn<list<string>>(['a', 'b']))
  END
  v9.CheckSourceSuccess(lines)

  lines =<< trim END
    vim9script

    class A
      static def Fn<>()
      enddef
    endclass
    defcompile
  END
  v9.CheckSourceFailure(lines, "E1555: Empty type list specified for generic 'Fn'", 4)

  lines =<< trim END
    vim9script

    class A
      static def Fn<,>()
      enddef
    endclass
    defcompile
  END
  v9.CheckSourceFailure(lines, "E1008: Missing <type> after <,>()", 4)

  lines =<< trim END
    vim9script

    class A
      static def Fn<T>()
      enddef
    endclass
    A.Fn<>()
  END
  v9.CheckSourceFailureList(lines, ["E1555: Empty type list specified for generic 'Fn'"])

  lines =<< trim END
    vim9script

    class A
      static def Fn<T>()
      enddef
    endclass
    A.Fn<number, string>()
  END
  v9.CheckSourceFailure(lines, "E1556: Too many types specified for generic function 'Fn'", 7)

  lines =<< trim END
    vim9script

    class A
      static def Fn<X, Y>()
      enddef
    endclass
    A.Fn<string>()
  END
  v9.CheckSourceFailure(lines, "E1557: Not enough types specified for generic function 'Fn'", 7)

  lines =<< trim END
    vim9script

    class A
      static def Fn<T>()
      enddef
    endclass
    A.Fn()
  END
  v9.CheckSourceFailure(lines, "E1559: Type arguments missing for generic function 'Fn'", 7)

  lines =<< trim END
    vim9script

    class A
      static def Fn()
      enddef
    endclass
    A.Fn<number>()
  END
  v9.CheckSourceFailure(lines, 'E1560: Not a generic function: Fn', 7)
enddef

" Test for calling a generic class method from a def function
def Test_generic_class_method_call_from_another_method()
  var lines =<< trim END
    vim9script

    class A
      static def Fn<X>(t: X): X
        var n: X = t
        return n
      enddef
    endclass

    def Foo()
      assert_equal(['a', 'b'], A.Fn<list<string>>(['a', 'b']))
    enddef
    Foo()
  END
  v9.CheckSourceSuccess(lines)

  lines =<< trim END
    vim9script

    class A
      static def Fn<T>()
      enddef
    endclass

    def Foo()
      A.Fn<>()
    enddef
    defcompile
  END
  v9.CheckSourceFailureList(lines, ["E1555: Empty type list specified for generic 'Fn'"])

  lines =<< trim END
    vim9script

    class A
      static def Fn<T>()
      enddef
    endclass

    def Foo()
      A.Fn<number, string>()
    enddef
    defcompile
  END
  v9.CheckSourceFailure(lines, "E1556: Too many types specified for generic function 'Fn'", 1)

  lines =<< trim END
    vim9script

    class A
      static def Fn<X, Y>()
      enddef
    endclass

    def Foo()
      A.Fn<string>()
    enddef
    defcompile
  END
  v9.CheckSourceFailure(lines, "E1557: Not enough types specified for generic function 'Fn'", 1)

  lines =<< trim END
    vim9script

    class A
      static def Fn<T>()
      enddef
    endclass

    def Foo()
      A.Fn()
    enddef
    defcompile
  END
  v9.CheckSourceFailure(lines, "E1559: Type arguments missing for generic function 'Fn'", 1)

  lines =<< trim END
    vim9script

    class A
      static def Fn()
      enddef
    endclass

    def Foo()
      A.Fn<number>()
    enddef
    defcompile
  END
  v9.CheckSourceFailure(lines, 'E1560: Not a generic function: Fn', 1)
enddef

" Test for using a generic funcref from another method
def Test_generic_funcref_use_from_def_method()
  var lines =<< trim END
    vim9script

    def Foo<T>(t: T): T
      return t
    enddef

    def Fx()
      var Fn = Foo<list<string>>
      var x: list<string> = Fn(['abc', 'b'])
      assert_equal(['abc', 'b'], x)
    enddef
    Fx()
  END
  v9.CheckSourceSuccess(lines)

  # Assigning a generic function without specifying any type arguments
  lines =<< trim END
    vim9script

    def Foo<T>()
    enddef

    def Fx()
      var Fn = Foo
    enddef
    defcompile
  END
  v9.CheckSourceFailure(lines, 'E1559: Type arguments missing for generic function', 1)

  # Assigning a generic function specifying additional type arguments
  lines =<< trim END
    vim9script

    def Foo<T>()
    enddef

    def Fx()
      var Fn = Foo<number, string>
    enddef
    defcompile
  END
  v9.CheckSourceFailure(lines, 'E1556: Too many types specified for generic function', 1)

  # Assigning a generic function specifying less type arguments
  lines =<< trim END
    vim9script

    def Foo<X, Y>()
    enddef

    def Fx()
      var Fn = Foo<string>
    enddef
    defcompile
  END
  v9.CheckSourceFailure(lines, 'E1557: Not enough types specified for generic function', 1)

  # Assigning a generic function specifying an empty type argument list
  lines =<< trim END
    vim9script

    def Foo<T>()
    enddef

    def Fx()
      var Fn = Foo<>
    enddef
    defcompile
  END
  v9.CheckSourceFailure(lines, 'E1555: Empty type list specified for generic', 1)

  # Assigning a generic function specifying only the opening bracket
  lines =<< trim END
    vim9script

    def Foo<T>()
    enddef

    def Fx()
      var Fn = Foo<
    enddef
    defcompile
  END
  v9.CheckSourceFailure(lines, "E1554: Missing '>' in generic: <", 1)

  # Assigning a generic function without specifying the closing bracket
  lines =<< trim END
    vim9script

    def Foo<T>()
    enddef

    def Fx()
      var Fn = Foo<number
    enddef
    defcompile
  END
  v9.CheckSourceFailure(lines, "E1554: Missing '>' in generic: <number", 1)

  # Assigning a generic function without specifying a type after comma
  lines =<< trim END
    vim9script

    def Foo<X, Y>()
    enddef

    def Fx()
      var Fn = Foo<number,
    enddef
    defcompile
  END
  v9.CheckSourceFailure(lines, "E1554: Missing '>' in generic: <number,", 1)

  # Create a funcref to a regular function as a generic function
  lines =<< trim END
    vim9script

    def Foo()
    enddef

    def Fx()
      var Fn = Foo<number>
    enddef
    defcompile
  END
  v9.CheckSourceFailure(lines, 'E1560: Not a generic function: <SNR>', 1)

  # Call a generic funcref using a different argument type
  lines =<< trim END
    vim9script

    def Foo<T>(t: T)
    enddef

    def Fx()
      var Fn = Foo<string>
      Fn(10)
    enddef
    defcompile
  END
  v9.CheckSourceFailure(lines, 'E1013: Argument 1: type mismatch, expected string but got number', 2)

  # Assign a generic funcref return value to a variable of different type
  lines =<< trim END
    vim9script

    def Foo<T>(t: T): T
      return t
    enddef

    def Fx()
      var Fn = Foo<string>
      var x: number = Fn('abc')
    enddef
    defcompile
  END
  v9.CheckSourceFailure(lines, 'E1012: Type mismatch; expected number but got string', 2)
enddef

def Test_generic_vim9_lambda()
  var lines =<< trim END
    vim9script

    def Fn<A, B, C>()
      var Lambda = (x: A, y: B): C => x + y
      assert_equal(30, Lambda(10, 20))
    enddef

    Fn<number, number, number>()
  END
  v9.CheckSourceSuccess(lines)
enddef

" Test for calling a generic function without type arguments using a funcref
def Test_generic_func_funcref_missing_type_args()
  var lines =<< trim END
    vim9script
    class Pair<A, B>
      var a: A
      var b: B
    endclass
    def Take<T>(p: Pair<T, number>): number
      return 1
    enddef
    var F = Take
    F(Pair<string, number>.new('x', 1))
  END
  v9.CheckSourceFailure(lines, "E1559: Type arguments missing for generic function '<SNR>", 10)
enddef

def Test_generic_nested_def()
  var lines =<< trim END
    vim9script
    def F1<A, B, C>()
      def F2(x: A, y: B): C
        return x + y
      enddef
      assert_equal(30, F2(10, 20))
    enddef
    F1<number, number, number>()
  END
  v9.CheckSourceSuccess(lines)

  # Lambda function in a nested def function
  lines =<< trim END
    vim9script
    def F1<A, B, C>()
      def F2(): func
        var Lambda = (x: A, y: B): C => x + y
        return Lambda
      enddef
      var Fx = F2()
      assert_equal(60, Fx(20, 40))
    enddef
    F1<number, number, number>()
  END
  v9.CheckSourceSuccess(lines)

  # Nested generic function in a loop and used after the outer function
  # returned
  lines =<< trim END
    vim9script
    def Outer(): list<any>
      var n = 10
      var res = []
      for i in [1, 2]
        def Inner<T>(x: T): list<any>
          return [x, n]
        enddef
        res->add(Inner<number>(i))
      endfor
      def Last<T>(x: T): list<any>
        return [x, n]
      enddef
      res->add(Last<string>)
      return res
    enddef
    var r = Outer()
    assert_equal([[1, 10], [2, 10]], r[: 1])
    assert_equal(['a', 10], r[2]('a'))
  END
  v9.CheckSourceSuccess(lines)
enddef

" Test for type substitution in a generic function call.  Only the generic types
" should be substituted.  Other "any" types should be ignored.
def Test_generic_type_substitution()
  var lines =<< trim END
    vim9script
    def Fn<T>(a: any, b: T): any
      return a
    enddef
    assert_equal('abc', Fn<number>('abc', 20))
  END
  v9.CheckSourceSuccess(lines)
enddef

" Test for an enum, an interface, a type alias and void as a type argument
def Test_generic_func_type_arg_kinds()
  var lines =<< trim END
    vim9script
    interface I
    endinterface
    class C implements I
    endclass
    class D
    endclass
    enum E
      Yes, No
    endenum
    type A = list<number>
    def Id<T>(x: T): T
      return x
    enddef
    def Fn()
      assert_equal(E.No, Id<E>(E.No))
      assert_equal('object<C>', typename(Id<I>(C.new())))
      assert_equal([1], Id<A>([1]))
      assert_fails('Id<A>(["x"])', 'E1013: Argument 1: type mismatch, expected list<number> but got list<string>')
      assert_fails('Id<C>(D.new())', 'E1013: Argument 1: type mismatch, expected object<C> but got object<D>')
    enddef
    Fn()
    assert_equal(E.Yes, Id<E>(E.Yes))
    assert_fails('Id<I>(D.new())', 'E1013: Argument 1: type mismatch, expected object<I> but got object<D>')
  END
  v9.CheckSourceSuccess(lines)

  lines =<< trim END
    vim9script
    def Id<T>(x: T): T
      return x
    enddef
    Id<void>(1)
  END
  v9.CheckSourceFailure(lines, 'E1330: Invalid type used in variable declaration: void', 5)
enddef

" Test for a type variable used outside its generic function or as a value
def Test_generic_type_var_scope()
  var lines =<< trim END
    vim9script
    def Fn<T>(x: T): T
      return x
    enddef
    var y: T = 1
  END
  v9.CheckSourceFailure(lines, 'E1010: Type not recognized: T', 5)

  lines =<< trim END
    vim9script
    class C
    endclass
    def Fn<T>(x: any): bool
      return instanceof(x, T)
    enddef
    Fn<C>(C.new())
  END
  v9.CheckSourceFailure(lines, 'E1001: Variable not found: T', 1)
enddef

" Test for a global generic function g:MyFunc<T>
def Test_generic_global_function()
  var lines =<< trim END
    vim9script
    def g:Fn1<T>(a: T): T
      return a
    enddef
    assert_equal('abc', g:Fn1<string>('abc'))

    def Foo()
      assert_equal(['a', 'b'], g:Fn1<list<string>>(['a', 'b']))
    enddef
    Foo()
    delfunction g:Fn1
  END
  v9.CheckSourceSuccess(lines)

  # A funcref by name uses the function defined when it is called
  lines =<< trim END
    vim9script
    def g:GenRedef<T>(a: T): T
      return a
    enddef
    var F = g:GenRedef<number>
    def! g:GenRedef<T, U>(a: T): T
      return a
    enddef
    assert_fails('F(1)', "E1557: Not enough types specified for generic function 'GenRedef'")
    def! g:GenRedef(a: number): number
      return a + 1
    enddef
    assert_fails('F(1)', 'E1560: Not a generic function: GenRedef')
    assert_equal(2, g:GenRedef(1))
    delfunction g:GenRedef
  END
  v9.CheckSourceSuccess(lines)
enddef

" Test for calling a nested generic function
def Test_generic_function_call_nested()
  var lines =<< trim END
    vim9script

    def Id_<T>(o: T): T
      return o
    enddef

    class Test
      def Id<U>(o: U): U
        return Id_<U>(o)
      enddef
    endclass

    assert_equal(".", Id_<string>("."))
    assert_equal(0, Id_<number>(0))
    assert_equal(false, Id_<bool>(false))
    assert_equal([], Test.new().Id<any>([]))
    assert_equal(".", Test.new().Id<string>("."))
    assert_equal(0, Test.new().Id<number>(0))
    assert_equal(false, Test.new().Id<bool>(false))
  END
  v9.CheckSourceSuccess(lines)
enddef

" A global generic function defined in a :def function can be called, also
" after the script is sourced again (its types were freed, ASan only).
func Test_generic_global_func_defined_in_def()
  let lines =<< trim END
    vim9script
    def Outer()
      def g:NGen<T>(a: T): T
        return a
      enddef
    enddef
    if !exists('*g:NGen')
      Outer()
    endif
  END
  call writefile(lines, 'XngenScript.vim', 'D')
  source XngenScript.vim
  vim9cmd assert_equal(5, g:NGen<number>(5))
  source XngenScript.vim
  vim9cmd assert_equal('func(string): string', typename(g:NGen<string>))
  vim9cmd assert_equal('a', g:NGen<string>('a'))
  delfunction g:NGen
endfunc

" Test for an imported generic function foo#MyFunc<T>
def Test_generic_import()
  var lines =<< trim END
    vim9script
    export def Fn<A, B>(a: A, b: B): B
      return b
    enddef
    export def Foobar()
    enddef
  END
  writefile(lines, 'Ximport_generic.vim', 'D')

  lines =<< trim END
    vim9script
    import "./Ximport_generic.vim" as Foo
    assert_equal(20, Foo.Fn<string, number>('abc', 20))
    def MyFunc()
      assert_equal('xyz', Foo.Fn<number, string>(30, 'xyz'))
    enddef
    MyFunc()
  END
  v9.CheckSourceSuccess(lines)

  lines =<< trim END
    vim9script
    import "./Ximport_generic.vim" as Foo

    Foo.Fn<string>('abc', 20)
  END
  v9.CheckSourceFailure(lines, 'E1557: Not enough types specified for generic function', 4)

  lines =<< trim END
    vim9script
    import "./Ximport_generic.vim" as Foo

    def MyFunc()
      Foo.Fn<string>('abc', 20)
    enddef
    MyFunc()
  END
  v9.CheckSourceFailure(lines, 'E1557: Not enough types specified for generic function', 1)

  lines =<< trim END
    vim9script
    import "./Ximport_generic.vim" as Foo

    Foo.Fn<string, number>(10, 20)
  END
  v9.CheckSourceFailure(lines, 'E1013: Argument 1: type mismatch, expected string but got number', 4)

  lines =<< trim END
    vim9script
    import "./Ximport_generic.vim" as Foo

    def MyFunc()
      Foo.Fn<string, number>(10, 20)
    enddef
    MyFunc()
  END
  v9.CheckSourceFailure(lines, 'E1013: Argument 1: type mismatch, expected string but got number', 1)

  lines =<< trim END
    vim9script
    import "./Ximport_generic.vim" as Foo

    Foo.Fn(10, 20)
  END
  v9.CheckSourceFailure(lines, 'E1559: Type arguments missing for generic function', 4)

  lines =<< trim END
    vim9script
    import "./Ximport_generic.vim" as Foo

    def MyFunc()
      Foo.Fn(10, 20)
    enddef
    MyFunc()
  END
  v9.CheckSourceFailure(lines, 'E1559: Type arguments missing for generic function', 1)

  lines =<< trim END
    vim9script
    import "./Ximport_generic.vim" as Foo

    Foo.Fn<string, ('abc', 20)
  END
  v9.CheckSourceFailure(lines, "E1008: Missing <type> after <string,", 4)

  lines =<< trim END
    vim9script
    import "./Ximport_generic.vim" as Foo

    def MyFunc()
      Foo.Fn<string, ('abc', 20)
    enddef
    MyFunc()
  END
  v9.CheckSourceFailure(lines, "E1008: Missing <type> after <string, ", 1)

  lines =<< trim END
    vim9script
    import "./Ximport_generic.vim" as Foo

    Foo.Foobar<string>()
  END
  v9.CheckSourceFailure(lines, "E1560: Not a generic function: <SNR>", 4)

  lines =<< trim END
    vim9script
    import "./Ximport_generic.vim" as Foo

    def MyFunc()
      Foo.Foobar<string>()
    enddef
    MyFunc()
  END
  v9.CheckSourceFailure(lines, "E1560: Not a generic function: Foo", 1)

  lines =<< trim END
    vim9script
    import "./Ximport_generic.vim" as Foo

    Foo.Fx<string, number>('abc', 20)
  END
  v9.CheckSourceFailure(lines, 'E1048: Item not found in script: Fx', 4)

  lines =<< trim END
    vim9script
    import "./Ximport_generic.vim" as Foo

    def MyFunc()
      Foo.Fx<string, number>('abc', 20)
    enddef
    MyFunc()
  END
  v9.CheckSourceFailure(lines, 'E1048: Item not found in script: Fx', 1)

  # Source the script twice
  lines =<< trim END
    vim9script
    export def Fn<A>(a: list<A>): list<A>
      return a
    enddef
  END
  writefile(lines, 'Ximport_generic_2.vim', 'D')

  lines =<< trim END
    vim9script
    import "./Ximport_generic_2.vim" as Foo

    assert_equal([[{}]], Foo.Fn<list<dict<any>>>([[{}]]))
  END
  v9.CheckSourceSuccess(lines)
  v9.CheckSourceSuccess(lines)

  # A compiled call of an imported generic function still works after the
  # script that exports it is sourced again.
  lines =<< trim END
    vim9script
    export def Fn<T>(x: T): T
      return x
    enddef
  END
  writefile(lines, 'Ximport_generic_3.vim', 'D')
  lines =<< trim END
    vim9script
    import "./Ximport_generic_3.vim" as Foo
    def g:UseGeneric(): number
      return Foo.Fn<number>(5)
    enddef
  END
  v9.CheckSourceSuccess(lines)
  assert_equal(5, g:UseGeneric())
  source Ximport_generic_3.vim
  assert_equal(5, g:UseGeneric())
  delfunction g:UseGeneric
enddef

" Test for disassembling a generic function
def Test_generic_function_disassemble()
  var lines =<< trim END
    vim9script
    def Fn<A, B>(): A
      var x: A
      var y: B
      [x, y] = g:values
      return x
    enddef
    g:instr = execute('disassemble Fn<list<string>, dict<number>>')
  END
  v9.CheckScriptSuccess(lines)
  assert_match('<SNR>\d\+_Fn<list<string>, dict<number>>\_s*' ..
    'var x: A\_s*' ..
    '0 NEWLIST size 0\_s*' ..
    '1 SETTYPE list<string>\_s*' ..
    '2 STORE $0\_s*' ..
    'var y: B\_s*' ..
    '3 NEWDICT size 0\_s*' ..
    '4 SETTYPE dict<number>\_s*' ..
    '5 STORE $1\_s*' ..
    '\[x, y\] = g:values\_s*' ..
    '6 LOADG g:values\_s*\_s*' ..
    '7 CHECKTYPE list<any>|tuple<any> stack\[-1\]\_s*' ..
    '8 CHECKLEN 2\_s*' ..
    '9 ITEM 0\_s*' ..
    '10 CHECKTYPE list<string> stack\[-1\] var 1\_s*' ..
    '11 SETTYPE list<string>\_s*' ..
    '12 STORE $0\_s*' ..
    '13 ITEM 1\_s*' ..
    '14 CHECKTYPE dict<number> stack\[-1\] var 2\_s*' ..
    '15 SETTYPE dict<number>\_s*' ..
    '16 STORE $1\_s*' ..
    '17 DROP\_s*' ..
    'return x\_s*' ..
    '18 LOAD $0\_s*' ..
    '19 RETURN', g:instr)
  unlet g:instr

  lines =<< trim END
    vim9script
    disassemble Fn<number, dict<number>
  END
  v9.CheckScriptFailure(lines, "E1554: Missing '>' in generic: <number, dict<number>", 2)

  lines =<< trim END
    vim9script
    disassemble Fn<number, dict<number>>
  END
  v9.CheckScriptFailure(lines, 'E1061: Cannot find function Fn<number, dict<number>>', 2)

  lines =<< trim END
    vim9script
    disassemble Fn<number,
  END
  v9.CheckScriptFailure(lines, "E1554: Missing '>' in generic: <number,", 2)

  lines =<< trim END
    vim9script
    disassemble Fn<
  END
  v9.CheckScriptFailure(lines, "E1554: Missing '>' in generic: <", 2)

  lines =<< trim END
    vim9script
    def Fn()
    enddef
    disassemble Fn<number>
  END
  v9.CheckScriptFailure(lines, 'E1560: Not a generic function: Fn', 4)

  lines =<< trim END
    vim9script
    def Fn<T>()
    enddef
    disassemble Fn<number, string>
  END
  v9.CheckScriptFailure(lines, 'E1556: Too many types specified for generic function', 4)

  lines =<< trim END
    vim9script
    def Fn<T>()
    enddef
    disassemble Fn
  END
  v9.CheckScriptFailure(lines, 'E1559: Type arguments missing for generic function', 4)

  lines =<< trim END
    vim9script
    def Fn<A, B>()
    enddef
    disassemble Fn<number>
  END
  v9.CheckScriptFailure(lines, 'E1557: Not enough types specified for generic function', 4)

  lines =<< trim END
    vim9script
    def Fn<A, B>()
    enddef
    disassemble Fn<>
  END
  v9.CheckScriptFailure(lines, "E1555: Empty type list specified for generic '<>'", 4)
enddef

" Test for disassembling a generic function calling another generic function
def Test_nested_generic_func_call_disassemble()
  var lines =<< trim END
    vim9script
    def Fn1<T>(o: T): T
      return o
    enddef

    def Fn2<U>(o: U): U
      return Fn1<U>(o)
    enddef

    g:instr1 = execute('disassemble Fn2<string>')
    g:instr2 = execute('disassemble Fn2<number>')
  END
  v9.CheckScriptSuccess(lines)
  assert_match('<SNR>\d\+_Fn2<string>\_s*' ..
    'return Fn1<U>(o)\_s*' ..
    '0 LOAD arg\[-1\]\_s*' ..
    '1 DCALL <SNR>\d\+_Fn1<string>(argc 1)\_s*' ..
    '2 RETURN\_s*', g:instr1)
  assert_match('<SNR>\d\+_Fn2<number>\_s*' ..
    'return Fn1<U>(o)\_s*' ..
    '0 LOAD arg\[-1\]\_s*' ..
    '1 DCALL <SNR>\d\+_Fn1<number>(argc 1)\_s*' ..
    '2 RETURN\_s*', g:instr2)

  unlet g:instr1
  unlet g:instr2
enddef

" Test for disassembling a generic object method
def Test_generic_disassemble_generic_obj_method()
  var lines =<< trim END
    vim9script
    class Foo
      def Fn<A, B>()
        var x: A
        var y: B
        [x, y] = g:values
      enddef
    endclass
    g:instr = execute('disassemble Foo.Fn<list<string>, dict<number>>')
  END
  v9.CheckScriptSuccess(lines)
  assert_match('Fn<list<string>, dict<number>>\_s*' ..
    'var x: A\_s*' ..
    '0 NEWLIST size 0\_s*' ..
    '1 SETTYPE list<string>\_s*' ..
    '2 STORE $1\_s*' ..
    'var y: B\_s*' ..
    '3 NEWDICT size 0\_s*' ..
    '4 SETTYPE dict<number>\_s*' ..
    '5 STORE $2\_s*' ..
    '\[x, y\] = g:values\_s*' ..
    '6 LOADG g:values\_s*' ..
    '7 CHECKTYPE list<any>|tuple<any> stack\[-1\]\_s*' ..
    '8 CHECKLEN 2\_s*' ..
    '9 ITEM 0\_s*' ..
    '10 CHECKTYPE list<string> stack\[-1\] var 1\_s*' ..
    '11 SETTYPE list<string>\_s*' ..
    '12 STORE $1\_s*' ..
    '13 ITEM 1\_s*' ..
    '14 CHECKTYPE dict<number> stack\[-1\] var 2\_s*' ..
    '15 SETTYPE dict<number>\_s*' ..
    '16 STORE $2\_s*' ..
    '17 DROP\_s*' ..
    '18 RETURN void', g:instr)
  unlet g:instr

  lines =<< trim END
    vim9script
    class Foo
      def Fn<X, Y>()
      enddef
    endclass
    disassemble Foo.Fn<number, dict<number>
  END
  v9.CheckScriptFailure(lines, "E1554: Missing '>' in generic: Fn<number, dict<number>", 6)

  lines =<< trim END
    vim9script
    class Foo
    endclass
    disassemble Foo.Fn<number, dict<number>>
  END
  v9.CheckScriptFailure(lines, 'E1337: Class variable "Fn" not found in class "Foo"', 4)

  lines =<< trim END
    vim9script
    class Foo
      def Fn<X, Y>()
      enddef
    endclass
    disassemble Foo.Fn<number,
  END
  v9.CheckScriptFailure(lines, "E1554: Missing '>' in generic: Fn<number,", 6)

  lines =<< trim END
    vim9script
    class Foo
      def Fn<X, Y>()
      enddef
    endclass
    disassemble Foo.Fn<
  END
  v9.CheckScriptFailure(lines, "E1554: Missing '>' in generic: Fn<", 6)

  lines =<< trim END
    vim9script
    class Foo
      def Fn()
      enddef
    endclass
    disassemble Foo.Fn<number>
  END
  v9.CheckScriptFailure(lines, 'E1560: Not a generic function: Fn', 6)

  lines =<< trim END
    vim9script
    class Foo
      def Fn<X>()
      enddef
    endclass
    disassemble Foo.Fn<number, string>
  END
  v9.CheckScriptFailure(lines, 'E1556: Too many types specified for generic function', 6)

  lines =<< trim END
    vim9script
    class Foo
      def Fn<X>()
      enddef
    endclass
    disassemble Foo.Fn
  END
  v9.CheckScriptFailure(lines, 'E1559: Type arguments missing for generic function', 6)

  lines =<< trim END
    vim9script
    class Foo
      def Fn<X, Y>()
      enddef
    endclass
    disassemble Foo.Fn<number>
  END
  v9.CheckScriptFailure(lines, 'E1557: Not enough types specified for generic function', 6)

  lines =<< trim END
    vim9script
    class Foo
      def Fn<X, Y>()
      enddef
    endclass
    disassemble Foo.Fn<>
  END
  v9.CheckScriptFailure(lines, "E1555: Empty type list specified for generic 'Fn'", 6)
enddef

" Test for disassembling a generic class method
def Test_generic_disassemble_generic_class_method()
  var lines =<< trim END
    vim9script
    class Foo
      static def Fn<A, B>()
        var x: A
        var y: B
        [x, y] = g:values
      enddef
    endclass
    g:instr = execute('disassemble Foo.Fn<list<string>, dict<number>>')
  END
  v9.CheckScriptSuccess(lines)
  assert_match('Fn<list<string>, dict<number>>\_s*' ..
    'var x: A\_s*' ..
    '0 NEWLIST size 0\_s*' ..
    '1 SETTYPE list<string>\_s*' ..
    '2 STORE $0\_s*' ..
    'var y: B\_s*' ..
    '3 NEWDICT size 0\_s*' ..
    '4 SETTYPE dict<number>\_s*' ..
    '5 STORE $1\_s*' ..
    '\[x, y\] = g:values\_s*' ..
    '6 LOADG g:values\_s*' ..
    '7 CHECKTYPE list<any>|tuple<any> stack\[-1\]\_s*' ..
    '8 CHECKLEN 2\_s*' ..
    '9 ITEM 0\_s*' ..
    '10 CHECKTYPE list<string> stack\[-1\] var 1\_s*' ..
    '11 SETTYPE list<string>\_s*' ..
    '12 STORE $0\_s*' ..
    '13 ITEM 1\_s*' ..
    '14 CHECKTYPE dict<number> stack\[-1\] var 2\_s*' ..
    '15 SETTYPE dict<number>\_s*' ..
    '16 STORE $1\_s*' ..
    '17 DROP\_s*' ..
    '18 RETURN void', g:instr)
  unlet g:instr

  lines =<< trim END
    vim9script
    class Foo
      static def Fn<X, Y>()
      enddef
    endclass
    disassemble Foo.Fn<number, dict<number>
  END
  v9.CheckScriptFailure(lines, "E1554: Missing '>' in generic: Fn<number, dict<number>", 6)

  lines =<< trim END
    vim9script
    class Foo
      static def Fn<X, Y>()
      enddef
    endclass
    disassemble Foo.Fn<number,
  END
  v9.CheckScriptFailure(lines, "E1554: Missing '>' in generic: Fn<number,", 6)

  lines =<< trim END
    vim9script
    class Foo
      static def Fn<X, Y>()
      enddef
    endclass
    disassemble Foo.Fn<
  END
  v9.CheckScriptFailure(lines, "E1554: Missing '>' in generic: Fn<", 6)

  lines =<< trim END
    vim9script
    class Foo
      static def Fn()
      enddef
    endclass
    disassemble Foo.Fn<number>
  END
  v9.CheckScriptFailure(lines, 'E1560: Not a generic function: Fn', 6)

  lines =<< trim END
    vim9script
    class Foo
      static def Fn<X>()
      enddef
    endclass
    disassemble Foo.Fn<number, string>
  END
  v9.CheckScriptFailure(lines, 'E1556: Too many types specified for generic function', 6)

  lines =<< trim END
    vim9script
    class Foo
      static def Fn<X>()
      enddef
    endclass
    disassemble Foo.Fn
  END
  v9.CheckScriptFailure(lines, 'E1559: Type arguments missing for generic function', 6)

  lines =<< trim END
    vim9script
    class Foo
      static def Fn<X, Y>()
      enddef
    endclass
    disassemble Foo.Fn<number>
  END
  v9.CheckScriptFailure(lines, 'E1557: Not enough types specified for generic function', 6)

  lines =<< trim END
    vim9script
    class Foo
      static def Fn<X, Y>()
      enddef
    endclass
    disassemble Foo.Fn<>
  END
  v9.CheckScriptFailure(lines, "E1555: Empty type list specified for generic 'Fn'", 6)
enddef

" Test for disassembling a generic function using a Funcref variable
def Test_generic_disassemble_variable()
  var lines =<< trim END
    vim9script

    def Foo<T>()
      echomsg "Foo"
    enddef

    var Fn = Foo<string>
    g:instr = execute('disassemble Fn')
  END
  v9.CheckScriptSuccess(lines)
  assert_match('<SNR>\d\+_Foo<string>\_s*' ..
    'echomsg "Foo"\_s*' ..
    '0 PUSHS "Foo"\_s*' ..
    '1 ECHOMSG 1\_s*' ..
    '2 RETURN void\_s*', g:instr)
  unlet g:instr
enddef

" Disassemble a generic function using a type variable with the same name as
" a type alias defined after the function
def Test_generic_disassemble_type_var_name_defined_later()
  var lines =<< trim END
    vim9script
    def Foo<T>(): T
      var y: T = g:val
      return y
    enddef
    type T = string
    g:instr = execute('disassemble Foo<number>')
  END
  v9.CheckScriptSuccess(lines)
  assert_match('<SNR>\d\+_Foo<number>\_s*' ..
    'var y: T = g:val\_s*' ..
    '0 LOADG g:val\_s*' ..
    '1 CHECKTYPE number stack\[-1\]\_s*' ..
    '2 STORE $0\_s*' ..
    'return y\_s*' ..
    '3 LOAD $0\_s*' ..
    '4 RETURN', g:instr)
  unlet g:instr
enddef

" Test for a type variable name that is already used
def Test_generic_duplicate_names()
  var lines =<< trim END
    vim9script
    def Fn<A, B, A>()
    enddef
    defcompile
  END
  v9.CheckScriptFailure(lines, 'E1561: Duplicate type variable name: A', 2)

  lines =<< trim END
    vim9script
    class A
    endclass
    def Fn<A, B>()
    enddef
    defcompile
  END
  v9.CheckScriptFailure(lines, 'E1041: Redefining script item: "A"', 4)

  lines =<< trim END
    vim9script
    type A = number
    def Fn<A, B>()
    enddef
    defcompile
  END
  v9.CheckScriptFailure(lines, 'E1041: Redefining script item: "A"', 3)

  lines =<< trim END
    vim9script
    var B = 'abc'
    def Fn<A, B>()
    enddef
    defcompile
  END
  v9.CheckScriptFailure(lines, 'E1041: Redefining script item: "B"', 3)

  lines =<< trim END
    vim9script
    def Fn1<A, B>()
    enddef
    def Fn2<A, B>()
    enddef
    defcompile
  END
  v9.CheckScriptSuccess(lines)

  lines =<< trim END
    vim9script

    def I<A>(x: A): A
      return x
    enddef

    def Id<I>(x: I): I
      return x
    enddef
  END
  v9.CheckScriptFailure(lines, 'E1041: Redefining script item: "I"', 7)
enddef

" Test for a type alias or class with the name of a type variable, defined
" after the generic function
def Test_generic_type_var_name_defined_later()
  var lines =<< trim END
    vim9script
    def Fn<T>(x: T): T
      var y: T = x
      return <T>y
    enddef
    type T = string
    assert_equal(3, Fn<number>(3))
    assert_equal('abc', Fn<string>('abc'))
    var s: T = 'xyz'
    assert_equal('xyz', s)
  END
  v9.CheckScriptSuccess(lines)

  lines =<< trim END
    vim9script
    def Fn<T>(x: T): T
      var y: T = x
      return y
    enddef
    class T
    endclass
    assert_equal(3, Fn<number>(3))
  END
  v9.CheckScriptSuccess(lines)

  # type variable used in a lambda in the generic function
  lines =<< trim END
    vim9script
    def Fn<T>(x: T): T
      var F = (): T => {
        var y: T = x
        return y
      }
      return F()
    enddef
    type T = string
    assert_equal(3, Fn<number>(3))
  END
  v9.CheckScriptSuccess(lines)

  # type variable of a generic method
  lines =<< trim END
    vim9script
    class A
      def Fn<T>(x: T): T
        var y: T = x
        return y
      enddef
    endclass
    type T = string
    assert_equal(3, A.new().Fn<number>(3))
  END
  v9.CheckScriptSuccess(lines)
enddef

" Test for nested generic functions
def Test_generic_nested_functions()
  var lines =<< trim END
    vim9script
    def Fn<T>(t: T): T
      def Fx<A>(a: A): A
        return a
      enddef
      return Fx<number>(t)
    enddef
    assert_equal(100, Fn<number>(100))
  END
  v9.CheckScriptSuccess(lines)

  # Use the generic type from the outer generic function
  lines =<< trim END
    vim9script
    def Fn<A, B>(b: B): B
      def Fx<T>(t: T): T
        return t
      enddef
      return Fx<B>(b)
    enddef
    assert_equal(100, Fn<number, number>(100))
    assert_equal('abc', Fn<number, string>('abc'))
  END
  v9.CheckScriptSuccess(lines)

  # duplicate definition
  lines =<< trim END
    vim9script
    def Fn<T>()
      def Fn<A>()
      enddef
    enddef
    defcompile
  END
  v9.CheckScriptFailure(lines, 'E1073: Name already defined: Fn', 1)

  # overlaps with a script-local function
  lines =<< trim END
    vim9script
    def Fx()
    enddef
    def Fn<T>()
      def Fx<A>()
      enddef
    enddef
    defcompile
  END
  v9.CheckScriptFailure(lines, 'E1073: Name already defined: Fx', 1)

  # overlaps with another nested function
  lines =<< trim END
    vim9script
    def Fn<T>()
      def Fx<A>()
      enddef
      def Fx<B>()
      enddef
    enddef
    defcompile
  END
  v9.CheckScriptFailure(lines, 'E1073: Name already defined: Fx', 3)

  # Empty list of types
  lines =<< trim END
    vim9script
    def Fn<T>()
      def Fx<>()
      enddef
    enddef
    defcompile
  END
  v9.CheckScriptFailure(lines, 'E1555: Empty type list specified for generic', 3)

  lines =<< trim END
    vim9script
    def Fn<T>()
      def Fx<,>()
      enddef
    enddef
    defcompile
  END
  v9.CheckScriptFailure(lines, 'E1008: Missing <type> after <', 3)

  # missing closing bracket in the inner generic function
  lines =<< trim END
    vim9script
    def Fn<T>()
      def Fx<A()
      enddef
    enddef
    defcompile
  END
  v9.CheckScriptFailure(lines, "E1553: Missing comma after type in generic: <A()", 3)

  lines =<< trim END
    vim9script
    def Fn<T>()
      def Fx<a>()
      enddef
    enddef
    defcompile
  END
  v9.CheckScriptFailure(lines, 'E1552: Type variable name must start with an uppercase letter: a>()', 1)

  # duplicate generic type
  lines =<< trim END
    vim9script
    def Fn<T>()
      def Fx<T>()
      enddef
    enddef
    defcompile
  END
  v9.CheckScriptFailure(lines, 'E1561: Duplicate type variable name: T', 1)
enddef

" Test for using a generic function in call() as a string
def Test_generic_function_use_in_call_function_as_string()
  var lines =<< trim END
    vim9script
    def Fn<A>(a: A): A
      return a
    enddef
    assert_equal(['a', 'b'], call("Fn<list<string>>", [['a', 'b']]))
  END
  v9.CheckSourceSuccess(lines)

  # Test for passing more types
  lines =<< trim END
    vim9script
    def Fn<A>()
    enddef
    call("Fn<number, string>", [])
  END
  v9.CheckSourceFailure(lines, 'E1556: Too many types specified for generic function', 4)

  # Test for passing less types
  lines =<< trim END
    vim9script
    def Fn<A, B>()
    enddef
    call("Fn<string>", [])
  END
  v9.CheckSourceFailure(lines, 'E1557: Not enough types specified for generic function', 4)

  # Test for passing empty types
  lines =<< trim END
    vim9script
    def Fn<A>()
    enddef
    call("Fn<>", [])
  END
  v9.CheckSourceFailure(lines, 'E1555: Empty type list specified for generic', 4)

  # Test for passing no types
  lines =<< trim END
    vim9script
    def Fn<A>()
    enddef
    call("Fn", [])
  END
  v9.CheckSourceFailure(lines, 'E1559: Type arguments missing for generic function', 4)

  # Test for missing types and closing bracket
  lines =<< trim END
    vim9script
    def Fn<A>()
    enddef
    call("Fn<", [])
  END
  v9.CheckSourceFailure(lines, "E1554: Missing '>' in generic: <", 4)

  # Test for missing types
  lines =<< trim END
    vim9script
    def Fn<A>()
    enddef
    call("Fn<number", [])
  END
  v9.CheckSourceFailure(lines, "E1554: Missing '>' in generic: <number", 4)

  # Test for missing types
  lines =<< trim END
    vim9script
    def Fn<A, B>()
    enddef
    call("Fn<number,", [])
  END
  v9.CheckSourceFailure(lines, "E1554: Missing '>' in generic: <number,", 4)

  # Test for missing types
  lines =<< trim END
    vim9script
    def Fn<A, B>()
    enddef
    call("Fn<number,>", [])
  END
  v9.CheckSourceFailure(lines, "E1069: White space required after ',': <number,>", 4)

  # Test for missing types
  lines =<< trim END
    vim9script
    def Fn<A, B>()
    enddef
    call("Fn<number, >", [])
  END
  v9.CheckSourceFailure(lines, 'E1008: Missing <type> after <number, >', 4)

  # Test for calling a non-existing generic function
  lines =<< trim END
    vim9script
    call("FooBar<number>", [])
  END
  v9.CheckSourceFailure(lines, 'E1558: Unknown generic function', 2)

  # Test for calling a regular function as a generic function
  lines =<< trim END
    vim9script
    def Fn()
    enddef
    call("Fn<number>", [])
  END
  v9.CheckSourceFailure(lines, 'E1560: Not a generic function: <SNR>', 4)
enddef

" Test for using a generic function in call() as a string in a method
def Test_generic_use_in_call_func_as_string_in_method()
  var lines =<< trim END
    vim9script
    def Fn<A>(a: A): A
      return a
    enddef
    def Foo()
      assert_equal(['a', 'b'], call("Fn<list<string>>", [['a', 'b']]))
    enddef
    Foo()
  END
  v9.CheckSourceSuccess(lines)

  # Test for passing more types
  lines =<< trim END
    vim9script
    def Fn<A>()
    enddef
    def Foo()
      call("Fn<number, string>", [])
    enddef
    Foo()
  END
  v9.CheckSourceFailure(lines, 'E1556: Too many types specified for generic function', 1)

  # Test for passing less types
  lines =<< trim END
    vim9script
    def Fn<A, B>()
    enddef
    def Foo()
      call("Fn<string>", [])
    enddef
    Foo()
  END
  v9.CheckSourceFailure(lines, 'E1557: Not enough types specified for generic function', 1)

  # Test for passing empty types
  lines =<< trim END
    vim9script
    def Fn<A>()
    enddef
    def Foo()
      call("Fn<>", [])
    enddef
    Foo()
  END
  v9.CheckSourceFailure(lines, 'E1555: Empty type list specified for generic', 1)

  # Test for passing no types
  lines =<< trim END
    vim9script
    def Fn<A>()
    enddef
    def Foo()
      call("Fn", [])
    enddef
    Foo()
  END
  v9.CheckSourceFailure(lines, 'E1559: Type arguments missing for generic function', 1)

  # Test for missing types and closing bracket
  lines =<< trim END
    vim9script
    def Fn<A>()
    enddef
    def Foo()
      call("Fn<", [])
    enddef
    Foo()
  END
  v9.CheckSourceFailure(lines, "E1554: Missing '>' in generic: <", 1)

  # Test for missing types
  lines =<< trim END
    vim9script
    def Fn<A>()
    enddef
    def Foo()
      call("Fn<number", [])
    enddef
    Foo()
  END
  v9.CheckSourceFailure(lines, "E1554: Missing '>' in generic: <number", 1)

  # Test for missing types
  lines =<< trim END
    vim9script
    def Fn<A, B>()
    enddef
    def Foo()
      call("Fn<number,", [])
    enddef
    Foo()
  END
  v9.CheckSourceFailure(lines, "E1554: Missing '>' in generic: <number,", 1)

  # Test for missing types
  lines =<< trim END
    vim9script
    def Fn<A, B>()
    enddef
    def Foo()
      call("Fn<number,>", [])
    enddef
    Foo()
  END
  v9.CheckSourceFailure(lines, "E1069: White space required after ',': <number,>", 1)

  # Test for missing types
  lines =<< trim END
    vim9script
    def Fn<A, B>()
    enddef
    def Foo()
      call("Fn<number, >", [])
    enddef
    Foo()
  END
  v9.CheckSourceFailure(lines, 'E1008: Missing <type> after <number, >', 1)

  # Test for calling a non-existing generic function
  lines =<< trim END
    vim9script
    def Foo()
      call("FooBar<number>", [])
    enddef
    Foo()
  END
  v9.CheckSourceFailure(lines, 'E1558: Unknown generic function', 1)

  # Test for calling a regular function as a generic function
  lines =<< trim END
    vim9script
    def Fn()
    enddef
    def Foo()
      call("Fn<number>", [])
    enddef
    Foo()
  END
  v9.CheckSourceFailure(lines, 'E1560: Not a generic function: <SNR>', 1)
enddef

" Test for using a generic function in call() as a funcref
def Test_generic_function_use_in_call_function_as_funcref()
  var lines =<< trim END
    vim9script
    def Fn<A>(a: A): A
      return a
    enddef
    assert_equal({a: 'xyz'}, call(Fn<dict<string>>, [{a: 'xyz'}]))
  END
  v9.CheckSourceSuccess(lines)

  # Test for passing more types
  lines =<< trim END
    vim9script
    def Fn<A>()
    enddef
    call(Fn<number, string>, [])
  END
  v9.CheckSourceFailure(lines, 'E1556: Too many types specified for generic function', 4)

  # Test for passing less types
  lines =<< trim END
    vim9script
    def Fn<A, B>()
    enddef
    call(Fn<string>, [])
  END
  v9.CheckSourceFailure(lines, 'E1557: Not enough types specified for generic function', 4)

  # Test for passing empty types
  lines =<< trim END
    vim9script
    def Fn<A>()
    enddef
    call(Fn<>, [])
  END
  v9.CheckSourceFailure(lines, 'E1555: Empty type list specified for generic', 4)

  # Test for passing no types
  lines =<< trim END
    vim9script
    def Fn<A>()
    enddef
    call(Fn, [])
  END
  v9.CheckSourceFailure(lines, 'E1559: Type arguments missing for generic function', 4)

  # Test for missing types and closing bracket
  lines =<< trim END
    vim9script
    def Fn<A>()
    enddef
    call(Fn<, [])
  END
  v9.CheckSourceFailure(lines, "E1008: Missing <type> after <", 4)

  # Test for missing types
  lines =<< trim END
    vim9script
    def Fn<A>()
    enddef
    call(Fn<number, [])
  END
  v9.CheckSourceFailure(lines, 'E1008: Missing <type> after <number,', 4)

  # Test for missing types
  lines =<< trim END
    vim9script
    def Fn<A, B>()
    enddef
    call(Fn<number,, [])
  END
  v9.CheckSourceFailure(lines, "E1069: White space required after ',': <number,, [])", 4)

  # Test for missing types
  lines =<< trim END
    vim9script
    def Fn<A, B>()
    enddef
    call(Fn<number,>, [])
  END
  v9.CheckSourceFailure(lines, "E1069: White space required after ',': <number,>, [])", 4)

  # Test for missing types
  lines =<< trim END
    vim9script
    def Fn<A, B>()
    enddef
    call(Fn<number, >, [])
  END
  v9.CheckSourceFailure(lines, 'E1008: Missing <type> after <number, >', 4)

  # Test for calling a non-existing generic function
  lines =<< trim END
    vim9script
    call(FooBar<number>, [])
  END
  v9.CheckSourceFailure(lines, 'E121: Undefined variable: FooBar', 2)

  # Test for calling a regular function as a generic function
  lines =<< trim END
    vim9script
    def Fn()
    enddef
    call(Fn<number>, [])
  END
  v9.CheckSourceFailure(lines, 'E1560: Not a generic function: Fn', 4)
enddef

" Test for using a generic function with the :call command
def Test_generic_function_use_call_cmd()
  var lines =<< trim END
    vim9script
    var funcArgs = {}
    def Fn<A>(a: A)
      funcArgs = a
    enddef
    call Fn<dict<string>>({a: 'xyz'})
    assert_equal({a: 'xyz'}, funcArgs)
  END
  v9.CheckSourceSuccess(lines)

  # Test for passing extra types
  lines =<< trim END
    vim9script
    def Fn<A>()
    enddef
    call Fn<number, string>()
  END
  v9.CheckSourceFailure(lines, 'E1556: Too many types specified for generic function', 4)

  # Test for passing less types
  lines =<< trim END
    vim9script
    def Fn<A, B>()
    enddef
    call Fn<string>()
  END
  v9.CheckSourceFailure(lines, 'E1557: Not enough types specified for generic function', 4)

  # Test for passing empty types
  lines =<< trim END
    vim9script
    def Fn<A>()
    enddef
    call Fn<>()
  END
  v9.CheckSourceFailure(lines, 'E1555: Empty type list specified for generic', 4)

  # Test for passing no types
  lines =<< trim END
    vim9script
    def Fn<A>()
    enddef
    call Fn()
  END
  v9.CheckSourceFailure(lines, 'E1559: Type arguments missing for generic function', 4)

  # Test for missing types and closing bracket
  lines =<< trim END
    vim9script
    def Fn<A>()
    enddef
    call Fn<()
  END
  v9.CheckSourceFailure(lines, "E1008: Missing <type> after <", 4)

  # Test for missing types
  lines =<< trim END
    vim9script
    def Fn<A>()
    enddef
    call Fn<number, ()
  END
  v9.CheckSourceFailure(lines, 'E1008: Missing <type> after <number,', 4)

  # Test for missing types
  lines =<< trim END
    vim9script
    def Fn<A, B>()
    enddef
    call Fn<number,,()
  END
  v9.CheckSourceFailure(lines, "E1069: White space required after ',': <number,,()", 4)

  # Test for missing types
  lines =<< trim END
    vim9script
    def Fn<A, B>()
    enddef
    call Fn<number,>()
  END
  v9.CheckSourceFailure(lines, "E1069: White space required after ',': <number,>()", 4)

  # Test for missing types
  lines =<< trim END
    vim9script
    def Fn<A, B>()
    enddef
    call Fn<number, >()
  END
  v9.CheckSourceFailure(lines, 'E1008: Missing <type> after <number, >', 4)

  # Test for calling a non-existing generic function
  lines =<< trim END
    vim9script
    call FooBar<number>()
  END
  v9.CheckSourceFailure(lines, 'E1558: Unknown generic function', 2)

  # Test for calling a regular function as a generic function
  lines =<< trim END
    vim9script
    def Fn()
    enddef
    call Fn<number>()
  END
  v9.CheckSourceFailure(lines, 'E1560: Not a generic function: <SNR>', 4)
enddef

" Test for :defer with a generic function and for catching run-time errors
" of a generic function call in a :def function
def Test_generic_func_defer_and_errors()
  var lines =<< trim END
    vim9script
    var calls: list<string>
    def g:DeferGen<T>(x: T)
      calls->add(typename(x))
    enddef
    def Fn()
      defer g:DeferGen<number>(1)
      defer g:DeferGen<list<string>>(['a'])
    enddef
    Fn()
    assert_equal(['list<string>', 'number'], calls)

    def DeferNoTypes()
      defer g:DeferGen(2)
    enddef
    assert_fails('DeferNoTypes()', "E1559: Type arguments missing for generic function 'DeferGen'")
    def DeferWrongType()
      defer g:DeferGen<number>('x')
    enddef
    assert_fails('DeferWrongType()', 'E1013: Argument 1: type mismatch, expected number but got string')

    def Caught(): list<string>
      var res: list<string>
      try
        call('g:DeferGen', [3])
      catch /E1559:/
        res->add('caught')
      finally
        res->add('finally')
      endtry
      silent! call('g:DeferGen<number, string>', [4])
      res->add('after silent')
      return res
    enddef
    assert_equal(['caught', 'finally', 'after silent'], Caught())
    delfunction g:DeferGen
  END
  v9.CheckSourceSuccess(lines)
enddef

" Test for using a generic function as the sort() callback
def Test_generic_function_with_sort()
  var lines =<< trim END
    vim9script

    def g:CompareByLength<T>(a: T, b: T): number
      return string(a)->strlen() - string(b)->strlen()
    enddef

    var l = ['aaaa', 'aaa', 'a', 'aa']
                      ->sort((a, b) => g:CompareByLength<string>(a, b))
    assert_equal(['a', 'aa', 'aaa', 'aaaa'], l)

    l = ['aaaa', 'aaa', 'a', 'aa']
                      ->sort(g:CompareByLength<string>)
    assert_equal(['a', 'aa', 'aaa', 'aaaa'], l)

    l = ['aaaa', 'aaa', 'a', 'aa']
                      ->sort(function(g:CompareByLength<string>))
    assert_equal(['a', 'aa', 'aaa', 'aaaa'], l)

    l = ['aaaa', 'aaa', 'a', 'aa']
                      ->sort(funcref('g:CompareByLength<string>'))
    assert_equal(['a', 'aa', 'aaa', 'aaaa'], l)

    l = ['aaaa', 'aaa', 'a', 'aa']
                      ->sort(function('g:CompareByLength<string>'))
    assert_equal(['a', 'aa', 'aaa', 'aaaa'], l)
  END
  v9.CheckSourceSuccess(lines)

  lines =<< trim END
    vim9script

    def Foo()
      var l = ['aaaa', 'aaa', 'a', 'aa']
                        ->sort((a, b) => g:CompareByLength<string>(a, b))
      assert_equal(['a', 'aa', 'aaa', 'aaaa'], l)

      l = ['aaaa', 'aaa', 'a', 'aa']
                        ->sort(g:CompareByLength<string>)
      assert_equal(['a', 'aa', 'aaa', 'aaaa'], l)

      l = ['aaaa', 'aaa', 'a', 'aa']
                        ->sort(function(g:CompareByLength<string>))
      assert_equal(['a', 'aa', 'aaa', 'aaaa'], l)

      l = ['aaaa', 'aaa', 'a', 'aa']
                        ->sort(funcref('g:CompareByLength<string>'))
      assert_equal(['a', 'aa', 'aaa', 'aaaa'], l)

      l = ['aaaa', 'aaa', 'a', 'aa']
                        ->sort(function('g:CompareByLength<string>'))
      assert_equal(['a', 'aa', 'aaa', 'aaaa'], l)
    enddef
    Foo()
  END
  v9.CheckSourceSuccess(lines)
  delfunction g:CompareByLength
enddef

" Test for using a generic function as a callback and in a partial
def Test_generic_function_as_callback()
  var lines =<< trim END
    vim9script
    def Add<T>(a: T, b: T): T
      return a + b
    enddef
    def IsEven<T>(idx: number, v: T): bool
      return v % 2 == 0
    enddef
    def TypeOf<T>(idx: number, v: T): string
      return typename(v)
    enddef
    assert_equal(['number', 'number'], map([1, 2], TypeOf<number>))
    assert_equal([2, 4], filter([1, 2, 3, 4], IsEven<number>))
    assert_fails('map([1, 2], TypeOf<string>)', 'E1013: Argument 2: type mismatch, expected string but got number')
    assert_equal(15, function('Add<number>', [10])(5))
    assert_equal(15, funcref('Add<number>', [10])(5))
    assert_equal(15, funcref(Add<number>, [10])(5))
    assert_equal([1, 2], funcref('Add<list<number>>', [[1]])([2]))
    assert_fails("funcref('Add<number>', [10])('x')", 'E1013: Argument 2: type mismatch, expected number but got string')

    def Fn(): list<any>
      var P = function(Add<number>, [10])
      return [P(6), map([1], TypeOf<number>), filter([1, 2], IsEven<number>)]
    enddef
    assert_equal([16, ['number'], [2]], Fn())
  END
  v9.CheckSourceSuccess(lines)
enddef

" Test for calling a generic funcref through a variable of type any and for
" passing null values for a type variable
def Test_generic_funcref_any_and_null()
  var lines =<< trim END
    vim9script
    def Twice<T>(x: T): list<T>
      return [x, x]
    enddef
    var F: any = Twice<number>
    assert_equal([1, 1], F(1))
    assert_fails('F("x")', 'E1013: Argument 1: type mismatch, expected number but got string')
    def Fn(): list<number>
      var G: any = Twice<number>
      return G(2)
    enddef
    assert_equal([2, 2], Fn())
    def FnBad()
      var G: any = Twice<number>
      G('x')
    enddef
    assert_fails('FnBad()', 'E1013: Argument 1: type mismatch, expected number but got string')

    assert_true(Twice<list<number>>(null_list)[0] == null)
    assert_true(Twice<string>(null_string)[1] == null)
    assert_true(Twice<dict<number>>(null_dict)[0] == null)
    assert_fails('Twice<number>(null)', 'E1013: Argument 1: type mismatch, expected number but got special')
  END
  v9.CheckSourceSuccess(lines)
enddef

" Test for sourcing a script that defines a generic function again: a funcref
" to it by name and a compiled call use the new definition
def Test_generic_func_script_reload()
  var lines =<< trim END
    vim9script
    def Gen<T>(x: T): list<T>
      return BODY
    enddef
    g:GenRef = Gen<number>
    def g:UseGen(): list<number>
      return Gen<number>(3)
    enddef
  END
  writefile(mapnew(lines, (_, v) => substitute(v, 'BODY', '[x]', '')), 'XgenReload.vim', 'D')
  source XgenReload.vim
  var F = g:GenRef
  assert_equal([1], F(1))
  assert_equal([3], g:UseGen())

  writefile(mapnew(lines, (_, v) => substitute(v, 'BODY', '[x, x]', '')), 'XgenReload.vim')
  source XgenReload.vim
  assert_equal([1, 1], F(1))
  assert_equal([1, 1], g:GenRef(1))
  assert_equal([3, 3], g:UseGen())
  unlet g:GenRef
  delfunction g:UseGen
enddef

" Generic functions are Vim9 script only: a legacy script cannot define one or
" call one with type arguments
func Test_generic_func_in_legacy_script()
  let lines =<< trim END
    def g:LegacyGen<T>(x: T): T
      return x
    enddef
  END
  call v9.CheckSourceFailure(lines, "E124: Missing '(': g:LegacyGen<T>(x: T): T", 1)
  call assert_false(exists('*g:LegacyGen'))

  let lines =<< trim END
    func LegacyGen2<T>(x)
    endfunc
  END
  call v9.CheckSourceFailure(lines, "E124: Missing '(': LegacyGen2<T>(x)", 1)

  let lines =<< trim END
    vim9script
    def g:LegacyGen<T>(x: T): T
      return x
    enddef
  END
  call v9.CheckSourceSuccess(lines)
  call assert_fails('echo g:LegacyGen<number>(1)', 'E121: Undefined variable: g:LegacyGen')
  call assert_fails('call g:LegacyGen<number>(1)', 'E117: Unknown function: g:LegacyGen<number>')
  call assert_fails('echo call("g:LegacyGen<number>", [1])', 'E117: Unknown function: g:LegacyGen<number>')
  call assert_fails('echo g:LegacyGen(1)', "E1559: Type arguments missing for generic function 'LegacyGen'")
  " a Vim9 command in a legacy script can call it
  vim9cmd assert_equal(7, g:LegacyGen<number>(7))
  vim9cmd assert_equal(8, call('g:LegacyGen<number>', [8]))
  delfunction g:LegacyGen
endfunc

" Test for using a generic type in the return value of a function.
def Test_generic_function_func_ret_val()
  var lines =<< trim END
    vim9script

    def Id<U>(): func(U): U
      return (X: U) => X
    enddef

    assert_equal(123, Id<number>()(123))
    assert_equal(321, Id<func>()(Id<number>())(321))
    const F: func(number): number = Id<number>()
    var G: func(number): number
    G = Id<func>()(F)
    assert_equal('func(number): number', typename(G))
    assert_equal(456, G(456))

    G = Id<func(number): number>()(F)
    assert_equal(456, G(456))
  END
  v9.CheckSourceSuccess(lines)

  lines =<< trim END
    vim9script

    def Id<U>(): func(U): U
      return (X: U) => X
    enddef

    def Foo()
      assert_equal(123, Id<number>()(123))
      assert_equal(321, Id<func>()(Id<number>())(321))
      const F: func(number): number = Id<number>()
      var G: func(number): number
      G = Id<func>()(F)
      assert_equal('func(number): number', typename(G))
      assert_equal(456, G(456))

      G = Id<func(number): number>()(F)
      assert_equal(456, G(456))
    enddef
    Foo()
  END
  v9.CheckSourceSuccess(lines)
enddef

" Test for recursively calling a generic function
def Test_generic_function_recursive_call()
  var lines =<< trim END
    vim9script

    def Y0_<U>(): func(func(U): U): U
      return (F: func(U): U) => F(Y0_<U>()(F))
    enddef

    const Partial_: func(func(any): any): any = Y0_<any>()
    Partial_((x: any) => x)
  END
  v9.CheckSourceFailure(lines, "E132: Function call depth is higher than 'maxfuncdepth'", 1)

  lines =<< trim END
    vim9script

    def Y0_<U>(): func(func(U): U): U
      return (F: func(U): U) => F(Y0_<U>()(F))
    enddef

    def Foo()
      const Partial_: func(func(any): any): any = Y0_<any>()
      Partial_((x: any) => x)
    enddef
    Foo()
  END
  v9.CheckSourceFailure(lines, "E132: Function call depth is higher than 'maxfuncdepth'", 1)
enddef

" Test for overriding a generic object method
def Test_generic_object_method_override()
  var lines =<< trim END
    vim9script

    class A
      def Fn<T>(t: T): T
        return t
      enddef
    endclass

    class B extends A
      def Fn<T>(t: T): T
        return t
      enddef
    endclass

    var a = A.new()
    var b = B.new()
    assert_equal(10, a.Fn<number>(10))
    assert_equal('abc', b.Fn<string>('abc'))
    assert_equal(['a', 'b'], a.Fn<list<string>>(['a', 'b']))
    assert_equal({a: 10, b: 20}, b.Fn<dict<number>>({a: 10, b: 20}))
  END
  v9.CheckSourceSuccess(lines)
enddef

" Test for failures in overriding a generic object method
def Test_generic_object_method_override_fails()
  var lines =<< trim END
    vim9script

    class A
      def Fn<T>(t: T): T
        return t
      enddef
    endclass

    class B extends A
      def Fn(t: number): number
        return t
      enddef
    endclass
  END
  v9.CheckSourceFailure(lines, 'E1432: Overriding generic method "Fn" in class "A" with a concrete method', 13)

  lines =<< trim END
    vim9script

    class A
      def Fn(t: number): number
        return t
      enddef
    endclass

    class B extends A
      def Fn<T>(t: T): T
        return t
      enddef
    endclass
  END
  v9.CheckSourceFailure(lines, 'E1433: Overriding concrete method "Fn" in class "A" with a generic method', 13)

  lines =<< trim END
    vim9script

    class A
      def Fn<T>(t: T): T
        return t
      enddef
    endclass

    class B extends A
      def Fn<X, Y>(t: X): X
        return t
      enddef
    endclass
  END
  v9.CheckSourceFailure(lines, 'E1434: Mismatched number of type variables for generic method  "Fn" in class "A"', 13)

  lines =<< trim END
    vim9script

    class A
      def Fn<X, Y>(t: X): X
        return t
      enddef
    endclass

    class B extends A
      def Fn<T>(t: T): T
        return t
      enddef
    endclass
  END
  v9.CheckSourceFailure(lines, 'E1434: Mismatched number of type variables for generic method  "Fn" in class "A"', 13)
enddef

" Test for overriding a generic abstract object method
def Test_generic_abstract_object_method_override()
  var lines =<< trim END
    vim9script

    abstract class A
      abstract def Fn<T>(t: T): T
    endclass

    class B extends A
      def Fn<T>(t: T): T
        return t
      enddef
    endclass

    var b = B.new()
    assert_equal('abc', b.Fn<string>('abc'))
    assert_equal({a: 10, b: 20}, b.Fn<dict<number>>({a: 10, b: 20}))
  END
  v9.CheckSourceSuccess(lines)
enddef

" Test for failures in overriding a generic abstract method
def Test_generic_abstract_method_override_fails()
  var lines =<< trim END
    vim9script

    abstract class A
      abstract def Fn<T>(t: T): T
    endclass

    class B extends A
      def Fn(t: number): number
        return t
      enddef
    endclass
  END
  v9.CheckSourceFailure(lines, 'E1432: Overriding generic method "Fn" in class "A" with a concrete method', 11)

  lines =<< trim END
    vim9script

    abstract class A
      abstract def Fn(t: number): number
    endclass

    class B extends A
      def Fn<T>(t: T): T
        return t
      enddef
    endclass
  END
  v9.CheckSourceFailure(lines, 'E1433: Overriding concrete method "Fn" in class "A" with a generic method', 11)

  lines =<< trim END
    vim9script

    abstract class A
      abstract def Fn<T>(t: T): T
    endclass

    class B extends A
      def Fn<X, Y>(t: X): X
        return t
      enddef
    endclass
  END
  v9.CheckSourceFailure(lines, 'E1434: Mismatched number of type variables for generic method  "Fn" in class "A"', 11)

  lines =<< trim END
    vim9script

    abstract class A
      abstract def Fn<X, Y>(t: X): X
    endclass

    class B extends A
      def Fn<T>(t: T): T
        return t
      enddef
    endclass
  END
  v9.CheckSourceFailure(lines, 'E1434: Mismatched number of type variables for generic method  "Fn" in class "A"', 11)
enddef

" Test for a dict type using a type variable in a generic function
def Test_generic_func_dict_type()
  var lines =<< trim END
    vim9script
    def Fn<T>(d: dict<T>): dict<T>
      return d
    enddef
    assert_equal('func(dict<number>): dict<number>', typename(Fn<number>))
    assert_equal({a: 'x'}, Fn<string>({a: 'x'}))
    def Foo()
      assert_equal({a: 1}, Fn<number>({a: 1}))
    enddef
    Foo()
  END
  v9.CheckSourceSuccess(lines)

  lines =<< trim END
    vim9script
    def Fn<T>(d: dict<T>)
    enddef
    Fn<number>({a: 'x'})
  END
  v9.CheckSourceFailure(lines, 'E1013: Argument 1: type mismatch, expected dict<number> but got dict<string>', 4)

  lines =<< trim END
    vim9script
    def Fn<T>(d: dict<T>)
    enddef
    def Foo()
      Fn<string>({a: 1})
    enddef
    Foo()
  END
  v9.CheckSourceFailure(lines, 'E1013: Argument 1: type mismatch, expected dict<string> but got dict<number>', 1)
enddef

" Test for a type cast using a type variable in a lambda in a generic function
" or a method of a generic class
def Test_generic_type_cast_in_lambda()
  var lines =<< trim END
    vim9script
    g:X = 1
    def Fn<T>(): func
      return () => <T>g:X
    enddef
    def Fn2<T>(): func
      return () => [<list<T>>[g:X]]
    enddef
    class Box<T>
      def M(): func
        return () => <list<T>>[g:X]
      enddef
    endclass
    assert_equal(1, Fn<number>()())
    assert_equal([[1]], Fn2<number>()())
    assert_equal([1], Box<number>.new().M()())
    assert_fails('Fn<string>()()', 'E1012: Type mismatch; expected string but got number')
    assert_fails('Box<string>.new().M()()', 'E1012: Type mismatch; expected list<string> but got list<number>')

    # the type is not checked when the expression is skipped
    assert_equal(2, false ? <nosuch>1 : 2)
    unlet g:X
  END
  v9.CheckSourceSuccess(lines)
enddef

" Test for the type arguments of a generic method inherited from the parent
" class
def Test_generic_inherited_method_type_args()
  var lines =<< trim END
    vim9script
    class P
      def Id<U>(x: U): U
        return x
      enddef
    endclass
    class C extends P
    endclass
    assert_equal(3, C.new().Id<number>(3))
    C.new().Id<number>('str')
  END
  v9.CheckSourceFailure(lines, 'E1013: Argument 1: type mismatch, expected number but got string', 10)

  lines =<< trim END
    vim9script
    class P
      def Id<U>(x: U): U
        return x
      enddef
    endclass
    class C extends P
    endclass
    def Fn()
      var n: number = C.new().Id<number>('abc')
    enddef
    defcompile Fn
  END
  v9.CheckSourceFailure(lines, 'E1013: Argument 1: type mismatch, expected number but got string', 1)

  # The class type variable and the method type variable in a generic class
  for cls in ['B<number>', 'D']
    lines =<< trim eval END
      vim9script
      class A<T>
        var a: T
        def Both<U>(x: T, y: U): list<U>
          return [y]
        enddef
      endclass
      class B<T> extends A<T>
      endclass
      class D extends A<number>
      endclass
      assert_equal(['z'], {cls}.new(1).Both<string>(2, 'z'))
      def Fn()
        var l: list<string> = {cls}.new(1).Both<string>(2, 'z')
        assert_equal(['z'], l)
      enddef
      Fn()
      {cls}.new(1).Both<number>('x', 1)
    END
    v9.CheckSourceFailure(lines, 'E1013: Argument 1: type mismatch, expected number but got string', 18)
  endfor
enddef

" Test for calling a generic method with type arguments in a def function
" through an interface or a parent class.  The method of the object class is
" called with the same type arguments.
def Test_generic_method_call_through_interface()
  var lines =<< trim END
    vim9script
    interface I
      def Fn<T>(t: T): list<T>
      def Conv<U>(x: any): U
    endinterface
    class A implements I
      def Fn<T>(t: T): list<T>
        return [t]
      enddef
      def Conv<U>(x: any): U
        return x
      enddef
    endclass
    class P
      def Fn<T>(t: T): list<T>
        return [t, t]
      enddef
    endclass
    class C extends P
      def Fn<X>(t: X): list<X>
        return [t, t, t]
      enddef
    endclass

    def UseI(i: I): list<any>
      var l: list<string> = i.Fn<string>('a')
      return [l, typename(l), i.Conv<number>(3)]
    enddef
    def UseP(p: P): list<any>
      var l: list<number> = p.Fn<number>(1)
      return [l, typename(l)]
    enddef
    assert_equal([['a'], 'list<string>', 3], UseI(A.new()))
    assert_equal([[1, 1], 'list<number>'], UseP(P.new()))
    assert_equal([[1, 1, 1], 'list<number>'], UseP(C.new()))
    assert_match('METHODCALL I.Fn<string>(argc 1)',
          execute('disassemble UseI'))
    assert_match('METHODCALL P.Fn<number>(argc 1)',
          execute('disassemble UseP'))
  END
  v9.CheckSourceSuccess(lines)

  # The return type is checked with the type arguments of the call
  lines =<< trim END
    vim9script
    interface I
      def Conv<U>(x: any): U
    endinterface
    class A implements I
      def Conv<U>(x: any): U
        return x
      enddef
    endclass
    def Fn(i: I): any
      var s: string = i.Conv<string>(5)
      return s
    enddef
    Fn(A.new())
  END
  v9.CheckSourceFailure(lines, 'E1012: Type mismatch; expected string but got number', 1)

  # The same call is used with objects of different classes
  lines =<< trim END
    vim9script
    interface I
      def Fn<T>(t: T): list<T>
    endinterface
    class A implements I
      def Fn<T>(t: T): list<T>
        return [t]
      enddef
    endclass
    class B implements I
      def Fn<T>(t: T): list<T>
        return [t, t]
      enddef
    endclass
    class C extends B
    endclass
    def Fn(l: list<I>): list<any>
      var res = []
      for i in l
        var r: list<string> = i.Fn<string>('a')
        res->add(r)
      endfor
      return res
    enddef
    var objs: list<I> = [A.new(), A.new(), B.new(), C.new(), A.new()]
    assert_equal([['a'], ['a'], ['a', 'a'], ['a', 'a'], ['a']], Fn(objs))
    assert_equal([['a', 'a'], ['a']], Fn([B.new(), A.new()]))
  END
  v9.CheckSourceSuccess(lines)
enddef

" Test for using a nested generic function with type arguments
def Test_generic_nested_func_type_args()
  var lines =<< trim END
    vim9script
    def Fn()
      def Inner<U>(u: U): string
        return typename(u)
      enddef
      assert_equal('number', Inner<number>(5))
      assert_equal('string', Inner<string>('a'))
      Inner<number>('x')
    enddef
    Fn()
  END
  v9.CheckSourceFailure(lines, 'E1013: Argument 1: type mismatch, expected number but got string', 6)

  # Recursive call of a nested generic function
  lines =<< trim END
    vim9script
    def Fn(): number
      def Fact<U>(n: U): U
        return n <= 1 ? 1 : n * Fact<U>(n - 1)
      enddef
      return Fact<number>(5)
    enddef
    assert_equal(120, Fn())
  END
  v9.CheckSourceSuccess(lines)

  # Using a nested generic function in a lambda and in a nested function
  lines =<< trim END
    vim9script
    def Fn(): list<any>
      var sfx = '1'
      def Inner<U>(u: U): string
        return typename(u) .. sfx
      enddef
      def Fact<U>(n: U): U
        return n <= 1 ? 2 : n * Fact<U>(n - 1)
      enddef
      var L1 = () => Inner<number>(5)
      var L2 = () => () => Inner<string>('a')
      def Inner2(): string
        return Inner<bool>(true)
      enddef
      var L3 = () => Inner<list<number>>
      var L4 = () => Fact<number>(4)
      sfx = '2'
      return [L1, L2, Inner2, L3, L4]
    enddef
    var l = Fn()
    assert_equal('number2', l[0]())
    assert_equal('string2', l[1]()())
    assert_equal('bool2', l[2]())
    assert_equal('list<number>2', l[3]()([1]))
    assert_equal(48, l[4]())
    assert_fails('l[3]()("a")', 'E1013: Argument 1: type mismatch, expected list<number> but got string')
  END
  v9.CheckSourceSuccess(lines)

  # The type variable cannot have the name of the function
  lines =<< trim END
    vim9script
    def Fn()
      def Inner<A, Inner>(x: Inner): Inner
        return x
      enddef
    enddef
    defcompile Fn
  END
  v9.CheckSourceFailure(lines, 'E1041: Redefining script item: "Inner"', 1)

  lines =<< trim END
    vim9script
    def Fn()
      def Inner<Inn, InnerX>(x: Inn): Inn
        return x
      enddef
      assert_equal(3, Inner<number, string>(3))
    enddef
    Fn()
  END
  v9.CheckSourceSuccess(lines)
enddef

" Test for implementing an interface generic method with a method that has a
" different number of type variables
def Test_generic_interface_method_type_var_count()
  var lines =<< trim END
    vim9script

    interface I
      def Fn<T>(t: T): T
    endinterface

    class A implements I
      def Fn(t: number): number
        return t
      enddef
    endclass
  END
  v9.CheckSourceFailure(lines, 'E1438: Number of type variables of method "Fn" differs from interface "I"', 11)

  lines =<< trim END
    vim9script

    interface I
      def Fn(t: number): number
    endinterface

    class A implements I
      def Fn<T>(t: T): T
        return t
      enddef
    endclass
  END
  v9.CheckSourceFailure(lines, 'E1438: Number of type variables of method "Fn" differs from interface "I"', 11)

  lines =<< trim END
    vim9script

    interface I
      def Fn<T>(t: T): T
    endinterface

    class A implements I
      def Fn<X, Y>(t: X): X
        return t
      enddef
    endclass
  END
  v9.CheckSourceFailure(lines, 'E1438: Number of type variables of method "Fn" differs from interface "I"', 11)

  # The method is inherited from the parent class
  lines =<< trim END
    vim9script

    interface I
      def Fn<T>(t: T): T
    endinterface

    class A
      def Fn<X, Y>(t: X): X
        return t
      enddef
    endclass

    class B extends A implements I
    endclass
  END
  v9.CheckSourceFailure(lines, 'E1438: Number of type variables of method "Fn" differs from interface "I"', 14)

  # Same number of type variables with different names
  lines =<< trim END
    vim9script

    interface I
      def Fn<T>(t: T): T
      def Fn2<A, B>(a: A, b: B): B
    endinterface

    class A implements I
      def Fn<U>(t: U): U
        return t
      enddef
      def Fn2<X, Y>(a: X, b: Y): Y
        return b
      enddef
    endclass

    var i: I = A.new()
    assert_equal(3, i.Fn<number>(3))
    assert_equal('b', i.Fn2<number, string>(1, 'b'))
  END
  v9.CheckSourceSuccess(lines)
enddef

" Test for garbage collection with a nested generic function used in a closure
func Test_generic_nested_func_garbagecollect()
  let lines =<< trim END
    vim9script
    def Fn(): list<any>
      var sfx = ['1']
      def Inner<U>(u: U): string
        return typename(u) .. sfx[0]
      enddef
      def Fact<U>(n: U): U
        return n <= 1 ? 2 : n * Fact<U>(n - 1)
      enddef
      var L1 = () => Inner<number>(5)
      var L2 = () => () => Inner<string>('a')
      var L3 = () => Inner<list<number>>
      var L4 = () => Fact<number>(4)
      sfx = ['2']
      return [L1, L2, L3, L4]
    enddef
    var l = Fn()
    test_garbagecollect_now()
    assert_equal('number2', l[0]())
    var L = l[1]()
    test_garbagecollect_now()
    assert_equal('string2', L())
    var F = l[2]()
    l = []
    test_garbagecollect_now()
    assert_equal('list<number>2', F([1]))
    assert_equal(48, Fn()[3]())
  END
  call v9.CheckSourceSuccess(lines)
endfunc

" Test for a block lambda using the type variables of the generic function in
" the argument types and the return type
def Test_generic_block_lambda_arg_types()
  var lines =<< trim END
    vim9script
    def Fn<T>(v: T): T
      var L = (x: T): T => {
        return x
      }
      return L(v)
    enddef
    assert_equal(3, Fn<number>(3))
    assert_equal('a', Fn<string>('a'))
    def Fn2<T>(v: T): list<T>
      var L = (x: list<T>): list<T> => {
        return x
      }
      return L([v])
    enddef
    assert_equal([4], Fn2<number>(4))
  END
  v9.CheckSourceSuccess(lines)

  lines =<< trim END
    vim9script
    def Fn<T>(v: any): T
      var L = (x: T): T => {
        return x
      }
      return L(v)
    enddef
    Fn<string>(3)
  END
  v9.CheckSourceFailure(lines, 'E1013: Argument 1: type mismatch, expected string but got number', 4)
enddef

" Test for an error in the argument types or the return type of a generic
" function, the type variables must be freed
def Test_generic_func_define_error()
  var lines =<< trim END
    vim9script
    def Fn<T, U>(x: T, y: nosuch): U
    enddef
  END
  v9.CheckSourceFailure(lines, 'E1010: Type not recognized: nosuch', 2)

  lines =<< trim END
    vim9script
    def Fn<T>(x: T): nosuch
    enddef
  END
  v9.CheckSourceFailure(lines, 'E1010: Type not recognized: nosuch', 2)
enddef

" Test for calling a generic function with very long type arguments
def Test_generic_func_very_long_type_args()
  var types = repeat(['number'], 500)->join(', ')
  var lines =<< trim END
    vim9script
    def LongFn<T>(x: T): T
      return x
    enddef
  END
  var head = copy(lines)
  for cmd in ['call LongFn<TYPES>(1)',
              'echo call("LongFn<TYPES>", [1])',
              'var F = LongFn<TYPES>']
    lines = head + [substitute(cmd, 'TYPES', types, '')]
    v9.CheckSourceFailure(lines, "E1556: Too many types specified for generic function '<SNR>", 5)
  endfor

  # a long type argument
  var tuple = 'tuple<' .. repeat(['number'], 300)->join(', ') .. '>'
  var value = '(' .. repeat(['1'], 300)->join(', ') .. ')'
  lines = head + [$'call LongFn<{tuple}>({value})',
                  $'assert_equal(300, len(call("LongFn<{tuple}>", [{value}])))']
  v9.CheckSourceSuccess(lines)

  # legacy script with a function that is not generic
  lines =<< trim END
    function LongLegacyFn(x)
      return a:x
    endfunction
    call LongLegacyFn<TYPES>(1)
  END
  lines[3] = substitute(lines[3], 'TYPES', types, '')
  v9.CheckSourceFailure(lines, 'E117: Unknown function: LongLegacyFn<number, number', 4)
  delfunc g:LongLegacyFn
enddef

" A generic function that calls itself with a deeper type argument gives an
" error instead of running out of stack space.
def Test_generic_func_recursive_type_arg()
  var lines =<< trim END
    vim9script
    def Grow<T>(n: number, x: T): number
      if n <= 0
        return 0
      endif
      return 1 + Grow<list<T>>(n - 1, [x])
    enddef
    Grow<number>(3, 1)
  END
  v9.CheckSourceFailure(lines, "E132: Function call depth is higher than 'maxfuncdepth'", 4)

  lines =<< trim END
    vim9script
    def A<T>(n: number, x: T): number
      if n <= 0
        return 0
      endif
      return 1 + B<list<T>>(n - 1, [x])
    enddef
    def B<U>(n: number, x: U): number
      return A<U>(n, x)
    enddef
    A<number>(3, 1)
  END
  v9.CheckSourceFailure(lines, "E132: Function call depth is higher than 'maxfuncdepth'", 1)
enddef

" Test for an invalid type argument after valid ones in a def function, the
" parsed type arguments must be freed
def Test_generic_type_args_error_in_def()
  var lines =<< trim END
    vim9script
    def Fn<T, U>(x: T): T
      return x
    enddef
    def G()
      var F = Fn<number, nosuch>
    enddef
    defcompile G
  END
  v9.CheckSourceFailure(lines, 'E1010: Type not recognized: nosuch', 1)

  lines =<< trim END
    vim9script
    class A
      def M<T, U>(x: T): T
        return x
      enddef
    endclass
    def G()
      var a = A.new()
      echo a.M<number, nosuch>(1)
    enddef
    defcompile G
  END
  v9.CheckSourceFailure(lines, 'E1010: Type not recognized: nosuch', 2)
enddef

" Test for type variable names where one name starts with another one
def Test_generic_type_var_name_prefix()
  var lines =<< trim END
    vim9script
    def Fn<TT, T>(a: TT, b: T): list<any>
      return [a, b]
    enddef
    assert_equal([1, 'x'], Fn<number, string>(1, 'x'))
    def Fn2<Key, K, KeyX>(a: Key, b: K, c: KeyX): list<any>
      return [a, b, c]
    enddef
    assert_equal([1, 'x', true], Fn2<number, string, bool>(1, 'x', true))
  END
  v9.CheckSourceSuccess(lines)

  lines =<< trim END
    vim9script
    def Fn<TT, T, TT>()
    enddef
  END
  v9.CheckSourceFailure(lines, 'E1561: Duplicate type variable name: TT', 2)

  # a nested function
  lines =<< trim END
    vim9script
    def Outer<TT>(): string
      def Inner<T>(x: T): string
        return typename(x)
      enddef
      return Inner<number>(1)
    enddef
    assert_equal('number', Outer<string>())
  END
  v9.CheckSourceSuccess(lines)

  # "T" is not the type variable "TT"
  lines =<< trim END
    vim9script
    def Fn<TT>(x: T): T
      return x
    enddef
    Fn<number>(1)
  END
  v9.CheckSourceFailure(lines, 'E1010: Type not recognized: T', 2)
enddef

" Test for the function type of a generic function with variable arguments
def Test_generic_func_varargs_type()
  var lines =<< trim END
    vim9script
    def Fn<T>(...l: list<T>): list<T>
      return l
    enddef
    assert_equal('func(...list<number>): list<number>', typename(Fn<number>))
    var F: func(...list<number>): list<number> = Fn<number>
    assert_equal([1, 2], F(1, 2))
  END
  v9.CheckSourceSuccess(lines)

  lines =<< trim END
    vim9script
    def Fn<T>(...l: list<T>): list<T>
      return l
    enddef
    var F: func(...list<string>): list<number> = Fn<number>
  END
  v9.CheckSourceFailure(lines, 'E1012: Type mismatch; expected func(...list<string>): list<number> but got func(...list<number>): list<number>', 5)
enddef

" Test for a type variable with the name of the generic function
def Test_generic_type_var_same_as_func_name()
  var lines =<< trim END
    vim9script
    def Foo<Foo>(x: Foo): Foo
      return x
    enddef
  END
  v9.CheckSourceFailure(lines, 'E1041: Redefining script item: "Foo"', 2)

  lines =<< trim END
    vim9script
    def g:Foo<A, Foo>(x: A): Foo
      return x
    enddef
  END
  v9.CheckSourceFailure(lines, 'E1041: Redefining script item: "Foo"', 2)

  # Nested function
  lines =<< trim END
    vim9script
    def Outer()
      def Inner<Inner>(x: Inner): Inner
        return x
      enddef
    enddef
    Outer()
  END
  v9.CheckSourceFailure(lines, 'E1041: Redefining script item: "Inner"', 1)

  # Nested global function
  lines =<< trim END
    vim9script
    def Outer()
      def g:Inner2<A, Inner2>(x: A): Inner2
        return x
      enddef
    enddef
    Outer()
  END
  v9.CheckSourceFailure(lines, 'E1041: Redefining script item: "Inner2"', 1)

  # A name that starts with the function name is fine
  lines =<< trim END
    vim9script
    def Foo<FooX>(x: FooX): FooX
      return x
    enddef
    assert_equal(3, Foo<number>(3))
  END
  v9.CheckSourceSuccess(lines)
enddef

" Test for a type variable with the name of an autoload generic function
def Test_generic_type_var_same_as_autoload_func_name()
  mkdir('Xgenautoload/autoload', 'pR')
  var save_rtp = &rtp
  defer setbufvar('', '&rtp', save_rtp)
  exe 'set rtp^=' .. getcwd() .. '/Xgenautoload'

  # The type variable has the name of the function
  var lines =<< trim END
    vim9script
    export def Bar<Bar>(x: Bar): Bar
      return x
    enddef
  END
  writefile(lines, 'Xgenautoload/autoload/XgenBad.vim')

  # The type variable has the name of the autoload script, this is fine
  lines =<< trim END
    vim9script
    export def Bar<XgenGood>(x: XgenGood): XgenGood
      return x
    enddef
  END
  writefile(lines, 'Xgenautoload/autoload/XgenGood.vim')

  lines =<< trim END
    vim9script
    import autoload 'XgenGood.vim'
    assert_equal(5, XgenGood.Bar<number>(5))
    assert_equal(6, XgenGood#Bar<number>(6))
  END
  v9.CheckSourceSuccess(lines)

  lines =<< trim END
    vim9script
    XgenBad#Bar<number>(5)
  END
  v9.CheckSourceFailure(lines, 'E1041: Redefining script item: "Bar"', 2)
enddef

" Test for using a generic method to initialize an object member variable
def Test_generic_method_in_object_member_init_expr()
  var lines =<< trim END
    vim9script

    def Id<T>(o: T): T
      return o
    enddef

    class Test
      def Id<T>(o: T): T
        return o
      enddef

      # call the script-local "Id" function
      const name: string = Id<string>('Test')

      # call the object "Id" method
      const hello: string = this.Id<string>('hello')
    endclass

    var t = Test.new()
    assert_equal('Test', t.name)
    assert_equal('hello', t.hello)
  END
  v9.CheckSourceSuccess(lines)
enddef

" Test for using generic type variables in the enum constructor
def Test_generic_enum_constructor()
  var lines =<< trim END
    vim9script

    enum CommonPair
      HelloWorld<string, string>('hello', 'world'),
      Booleans<bool, bool>(true, false)

      const _fst: any
      const _snd: any

      def new<T, U>(fst: T, snd: U)
        this._fst = fst
        this._snd = snd
      enddef

      def string(): string
        return printf("(%s, %s)", this._fst, this._snd)
      enddef
    endenum

    assert_equal('(hello, world)', string(CommonPair.HelloWorld))
    assert_equal('(true, false)', string(CommonPair.Booleans))
  END
  v9.CheckSourceSuccess(lines)
enddef

" Test for errors in using generic type variables in the enum constructor
def Test_generic_enum_constructor_error()
  var lines =<< trim END
    vim9script
    enum Foo
      HelloWorld<string>('hello')
      def new(a: string)
      enddef
    endenum
  END
  v9.CheckSourceFailure(lines, 'E1560: Not a generic function: new', 6)

  lines =<< trim END
    vim9script
    enum Foo
      HelloWorld<string>('hello')
    endenum
  END
  v9.CheckSourceFailure(lines, 'E1560: Not a generic function: new', 4)

  lines =<< trim END
    vim9script
    enum Foo
      HelloWorld('hello')
      def new<T>(a: T)
      enddef
    endenum
  END
  v9.CheckSourceFailure(lines, "E1559: Type arguments missing for generic function 'new'", 6)

  lines =<< trim END
    vim9script
    enum Foo
      HelloWorld<string, string>('hello')
      def new<T>(a: T)
      enddef
    endenum
  END
  v9.CheckSourceFailure(lines, "E1556: Too many types specified for generic function 'new'", 6)

  lines =<< trim END
    vim9script
    enum Foo
      HelloWorld<string>('hello')
      def new<A, B>(a: A)
      enddef
    endenum
  END
  v9.CheckSourceFailure(lines, "E1557: Not enough types specified for generic function 'new'", 6)

  lines =<< trim END
    vim9script
    enum Foo
      One<string>(),
      HelloWorld<>()
      def new<T>()
      enddef
    endenum
  END
  v9.CheckSourceFailure(lines, "E1555: Empty type list specified for generic '<>()'", 4)

  lines =<< trim END
    vim9script
    enum Foo
      HelloWorld<number>()
      def new<>()
      enddef
    endenum
  END
  v9.CheckSourceFailure(lines, "E1555: Empty type list specified for generic 'new'", 4)

  lines =<< trim END
    vim9script
    enum Foo
      One<string>(),
      Two<A>()
      def new<T>()
      enddef
    endenum
  END
  v9.CheckSourceFailure(lines, "E1010: Type not recognized: A", 4)
enddef

" Test for a generic enum method
def Test_generic_enum_method()
  var lines =<< trim END
    vim9script
    enum Color
      Red, Blue
      def Pair<T>(x: T): list<any>
        return [this.name, x]
      enddef
      static def Make<T>(x: T): list<T>
        return [x]
      enddef
    endenum
    assert_equal(['Red', 1], Color.Red.Pair<number>(1))
    assert_equal(['s'], Color.Make<string>('s'))
    def Fn(c: Color): list<any>
      return [c.Pair<string>('a'), Color.Make<number>(2)]
    enddef
    assert_equal([['Blue', 'a'], [2]], Fn(Color.Blue))
    assert_fails('Color.Red.Pair<number>("a")', 'E1013: Argument 1: type mismatch, expected number but got string')
    assert_fails('Color.Red.Pair(1)', "E1559: Type arguments missing for generic function 'Pair'")
  END
  v9.CheckSourceSuccess(lines)

  lines =<< trim END
    vim9script
    enum Color
      Red
      def Pair<T>(x: T): list<any>
        return [this.name, x]
      enddef
    endenum
    def Fn()
      Color.Red.Pair<number>('a')
    enddef
    defcompile Fn
  END
  v9.CheckSourceFailure(lines, 'E1013: Argument 1: type mismatch, expected number but got string', 1)
enddef

" Test for using more than 10 type arguments
def Test_generic_max_type_args()
  var lines =<< trim END
    vim9script

    def Fn<A1, A2, A3, A4, A5, A6, A7, A8, A9, A10, A11, A12>(a1: A1): A1
      var x: A1 = a1
      return x
    enddef

    assert_equal(10, Fn<number, string, string, string, string, string, string, string, string, string, string, string>(10))

    assert_equal('abc', Fn<string, number, number, number, number, number, number, number, number, number, number, number>('abc'))
  END
  v9.CheckSourceSuccess(lines)
enddef

" Test for calling a generic function again after creating a generic class
" used in its return type failed
def Test_generic_func_class_init_failed()
  var lines =<< trim END
    vim9script
    var calls = 0
    def Init(): number
      calls += 1
      if calls == 1
        throw 'init failed'
      endif
      return 1
    enddef
    class Pair<A, B>
      static var s: number = Init()
      var a: A
    endclass
    def Make<T>(x: T): Pair<T, T>
      return Pair<T, T>.new(x)
    enddef
    var caught = false
    try
      Make<number>(1)
    catch /init failed/
      caught = true
    endtry
    assert_true(caught)
    assert_equal(2, Make<number>(2).a)
    def Fn()
      var p: Pair<number, number> = Make<number>(3)
      assert_equal(3, p.a)
    enddef
    Fn()
  END
  v9.CheckSourceSuccess(lines)
enddef

" vim: ts=8 sw=2 sts=2 expandtab tw=80 fdm=marker
