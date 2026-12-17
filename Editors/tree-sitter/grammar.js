const PREC = {
  ASSIGN: 1,
  LOGICAL_OR: 2,
  LOGICAL_AND: 3,
  BIT_OR: 4,
  BIT_XOR: 5,
  BIT_AND: 6,
  EQUALITY: 7,
  RELATIONAL: 8,
  SHIFT: 9,
  ADD: 10,
  MUL: 11,
  CAST: 12,
  UNARY: 13,
  POSTFIX: 14,
  CALL: 15,
  FIELD: 16,
};

module.exports = grammar({
  name: 'stella',

  word: $ => $.identifier,

  extras: $ => [
    /\s/,
    $.comment,
  ],

  conflicts: $ => [
    [$.for_statement, $.expression],
    [$._runtime_for, $.expression],
    [$.statement, $.expression],
    [$.tuple_or_array_literal, $.array_type],
    [$._primary_expression, $.type],
    [$._primary_expression, $.primitive_type],
    [$._expression_without_block, $.generic_call_expression, $.member_expression],
    [$._primary_expression, $.variant_init_expression],
    [$._postfix_expression, $.variant_init_expression],
    [$._const_type_argument, $.generic_call_expression, $.member_expression],
    [$._variable_declaration_body],
    [$.tuple_type, $.tuple_literal],
    [$.primitive_type, $.sized_primitive_type],
  ],

  rules: {
    source_file: $ => repeat($._top_item),

    _top_item: $ => choice($.mod_declaration, $._top_item_without_mod),

    _top_item_without_mod: $ => choice(
      $.import_declaration,
      $.function_declaration,
      $.macro_declaration,
      $.struct_declaration,
      $.union_declaration,
      $.enum_declaration,
      $.trait_declaration,
      $.impl_declaration,
      $.type_binding_declaration,
      $.variable_declaration,
      $.conditional_declaration,
      $.const_module_block,
    ),

    comment: $ => token(choice(
      seq('//', /.*/),
      seq('/*', /[^*]*\*+([^/*][^*]*\*+)*/, '/')
    )),

    // Attributes: $fn.abi(c), $mem.layout(16, 8), $!diag.discard, $[fn.abi(c), link.name]
    attribute_list: $ => repeat1(choice(
      seq('$[', commaSep($.attribute), optional(','), ']'),
      seq('$', $.attribute),
    )),

    _attribute_name_segment: $ => choice(
      $.identifier,
      'true',
      'false',
      'null',
      'mod',
      'import',
      'pub',
      'export',
      'extern',
      'fn',
      'let',
      'mut',
      'const',
      'struct',
      'union',
      'type',
      'enum',
      'if',
      'else',
      'for',
      'return',
      'yield',
      'break',
      'continue',
      'defer',
      'match',
      'asm',
      'volatile',
      'cast',
      'bitcast',
      'mutcast',
    ),

    attribute: $ => seq(
      optional(field('negated', '!')),
      field('name', alias(sep1($._attribute_name_segment, '.'), $.dotted_identifier)),
      optional(seq('(', commaSep($.attribute_argument), optional(','), ')'))
    ),

    attribute_argument: $ => choice(
      $.string_literal,
      $.integer_literal,
      $.float_literal,
      $.attribute,
    ),

    // Declaration names (single identifier or dotted namespace path)
    _decl_name: $ => choice(
      $.identifier,
      $.scoped_identifier,
    ),

    scoped_identifier: $ => prec.left(PREC.POSTFIX, seq(
      field('path', choice($.identifier, 'type', $.scoped_identifier)),
      '.',
      field('name', choice($.identifier, 'type'))
    )),

    // Declarations
    import_declaration: $ => seq(
      optional($.attribute_list),
      optional('pub'),
      'import',
      field('path', choice($.string_literal, $.dotted_identifier)),
      ';'
    ),

    function_declaration: $ => seq(
      optional($.attribute_list),
      optional(choice('pub', 'export', seq('pub', 'export'), seq('export', 'pub'))),
      optional(choice('extern', 'const')),
      'fn',
      field('name', $._decl_name),
      optional(field('type_parameters', $.type_parameters)),
      field('parameters', $.parameter_list),
      optional(field('return_type', $.type)),
      choice(field('body', $.block), ';')
    ),

    macro_declaration: $ => seq(
      optional($.attribute_list),
      optional('pub'),
      'macro',
      field('name', $._decl_name),
      optional(field('type_parameters', $.type_parameters)),
      field('parameters', $.parameter_list),
      optional(field('return_type', $.type)),
      choice(field('body', $.block), ';')
    ),

    mod_declaration: $ => seq(
      optional($.attribute_list),
      optional('pub'),
      'mod',
      field('name', alias(sep1(choice($.identifier, 'type'), '.'), $.dotted_identifier)),
      choice(
        seq('{', repeat($._top_item), '}'),
        ';'
      )
    ),

    struct_declaration: $ => seq(
      optional($.attribute_list),
      optional('pub'),
      'struct',
      field('name', $._decl_name),
      optional(field('type_parameters', $.type_parameters)),
      choice(
        seq('{', repeat($.struct_member), '}'),
        ';'
      )
    ),

    struct_member: $ => seq(
      optional($.attribute_list),
      optional('pub'),
      field('name', $.identifier),
      field('type', $.type),
      optional(',')
    ),

    union_declaration: $ => seq(
      optional($.attribute_list),
      optional('pub'),
      'union',
      field('name', $._decl_name),
      optional(field('type_parameters', $.type_parameters)),
      '{',
      repeat($.struct_member),
      '}'
    ),

    enum_declaration: $ => seq(
      optional($.attribute_list),
      optional('pub'),
      'enum',
      field('name', $._decl_name),
      optional(field('type_parameters', $.type_parameters)),
      optional(field('type', $.type)),
      '{',
      commaSep($.enum_member),
      optional(','),
      '}'
    ),

    enum_member: $ => seq(
      field('name', $.identifier),
      optional(choice(
        seq('(', commaSep($.type), optional(','), ')'),
        seq('{', commaSep($.enum_variant_field), optional(','), '}')
      )),
      optional(seq('=', field('value', $.expression)))
    ),

    enum_variant_field: $ => seq(
      field('name', $.identifier),
      field('type', $.type)
    ),

    conditional_declaration: $ => seq('const', $._module_if),

    const_module_block: $ => seq('const', $._const_module_body),

    _const_module_body: $ => seq(
      '{',
      repeat(choice(
        $._top_item_without_mod,
        alias($._module_if, $.conditional_declaration),
        alias($._const_nested_mod, $.mod_declaration)
      )),
      '}'
    ),

    _const_nested_mod: $ => seq(
      optional($.attribute_list),
      optional('pub'),
      'mod',
      field('name', alias(sep1(choice($.identifier, 'type'), '.'), $.dotted_identifier)),
      $._const_module_body
    ),

    _module_if: $ => seq(
      'if',
      field('condition', $._expression_without_block),
      field('consequence', $._const_module_body),
      optional(seq('else', field('alternative', choice($._module_if, $._const_module_body))))
    ),

    trait_declaration: $ => seq(
      optional($.attribute_list),
      optional('pub'),
      'trait',
      field('name', $._decl_name),
      optional(field('type_parameters', $.type_parameters)),
      '{',
      repeat($.trait_member),
      '}'
    ),

    trait_member: $ => seq(
      optional($.attribute_list),
      optional('pub'),
      choice('fn', 'macro'),
      field('name', $.identifier),
      optional(field('type_parameters', $.type_parameters)),
      field('parameters', $.parameter_list),
      optional(field('return_type', $.type)),
      choice(field('body', $.block), ';')
    ),

    impl_declaration: $ => seq(
      optional($.attribute_list),
      optional('pub'),
      'impl',
      optional(field('type_parameters', $.type_parameters)),
      choice(
        seq(
          field('trait', $.named_type),
          'for',
          field('type', $.type)
        ),
        field('type', $.type)
      ),
      '{',
      repeat(choice($.function_declaration, $.macro_declaration, $.variable_declaration)),
      '}'
    ),

    type_binding_declaration: $ => prec(1, seq(
      optional($.attribute_list),
      optional('pub'),
      'const',
      'let',
      field('name', $._decl_name),
      optional(field('type_parameters', $.type_parameters)),
      'type',
      '=',
      field('target', $.type),
      ';'
    )),

    tuple_pattern: $ => seq(
      '(',
      commaSep(choice($.tuple_pattern, seq(optional('mut'), $.identifier))),
      optional(','),
      ')'
    ),

    _variable_declaration_body: $ => seq(
      optional($.attribute_list),
      optional(choice('pub', 'export', seq('pub', 'export'), seq('export', 'pub'))),
      optional('extern'),
      choice(
        seq('let', repeat(choice('static', 'thread_local', 'mut'))),
        seq('const', 'let'),
      ),
      choice(
        seq(
          field('name', $._decl_name),
          optional(field('type_parameters', $.type_parameters)),
          optional(field('type', $.type)),
          optional(seq('=', field('value', $.expression))),
          repeat(seq(
            ',',
            optional('mut'),
            field('name', $.identifier),
            optional(field('type', $.type)),
            optional(seq('=', field('value', $.expression)))
          ))
        ),
        seq(
          field('pattern', $.tuple_pattern),
          optional(field('type', $.type)),
          '=',
          field('value', $.expression)
        )
      )
    ),

    variable_declaration: $ => seq(
      $._variable_declaration_body,
      ';'
    ),

    parameter_list: $ => seq(
      '(',
      commaSep(choice($.parameter, $.variadic_parameter)),
      optional(','),
      ')'
    ),

    parameter: $ => seq(
      optional($.attribute_list),
      optional('mut'),
      field('name', choice($.identifier, 'Self')),
      field('type', $.type),
      optional(seq('=', field('default', $.expression)))
    ),

    variadic_parameter: $ => '...',

    type_parameters: $ => seq(
      '<',
      commaSep1($.type_parameter),
      optional(','),
      '>'
    ),

    type_parameter: $ => choice(
      seq(
        'const',
        field('name', $.identifier),
        field('type', $.type)
      ),
      seq(
        field('name', $.identifier),
        optional(choice(
          prec(2, sep1(field('constraint', $.generic_type_marker), '|')),
          prec(1, sep1(field('bound', $.type), '+')),
          field('type', $.type)
        ))
      )
    ),

    type_arguments: $ => seq(
      '<',
      commaSep1(choice($.type, $._const_type_argument)),
      optional(','),
      '>'
    ),

    _const_type_argument: $ => choice(
      $._postfix_expression,
      alias($._const_arg_binary, $.binary_expression),
      alias($._const_arg_unary, $.unary_expression),
      alias($._const_arg_cast, $.cast_expression)
    ),

    _const_arg_binary: $ => binaryOperators(
      $._const_type_argument, choice('<', '<=', '>=')
    ),

    _const_arg_unary: $ => prec.right(PREC.UNARY, seq(
      field('operator', choice('!', '~', '-', '*', '&')),
      field('argument', $._const_type_argument)
    )),

    _const_arg_cast: $ => choice(
      prec.left(PREC.CAST, seq(
        field('value', $._const_type_argument),
        field('operator', choice('cast', 'bitcast')),
        field('type', choice('_', $.type))
      )),
      prec.left(PREC.CAST, seq(
        field('value', $._const_type_argument),
        field('operator', 'mutcast')
      ))
    ),

    // Statements
    statement: $ => choice(
      $.block,
      $.const_block,
      $.if_statement,
      $.for_statement,
      $.match_statement,
      $.return_statement,
      $.yield_statement,
      $.break_statement,
      $.continue_statement,
      $.unreachable_statement,
      $.defer_statement,
      $.asm_statement,
      $.variable_declaration,
      $.expression_statement,
      ';'
    ),

    block: $ => seq(
      '{',
      repeat($.statement),
      optional($.expression),
      '}'
    ),

    const_block: $ => seq('const', $.block),

    if_statement: $ => seq(optional('const'), $._if_body),

    _if_body: $ => seq(
      'if',
      field('condition', $._expression_without_block),
      field('consequence', $.block),
      optional(seq('else', field('alternative', choice(alias($._if_body, $.if_statement), $.block))))
    ),

    for_statement: $ => seq(optional('const'), $._runtime_for),

    _runtime_for: $ => seq(
      'for',
      choice(
        seq(
          field('initializer', repeat1($.variable_declaration)),
          optional(field('condition', $._expression_without_block)),
          optional(seq(';', optional(field('step', sep1($._expression_without_block, ';'))))),
          field('body', $.block)
        ),
        seq(
          optional(field('condition', $._expression_without_block)),
          repeat1(seq(';', optional(field('step', $._expression_without_block)))),
          field('body', $.block)
        ),
        seq(
          optional(field('condition', $._expression_without_block)),
          field('body', $.block)
        )
      )
    ),

    match_statement: $ => seq(
      'match',
      field('value', $._expression_without_block),
      '{',
      repeat($.match_arm),
      optional($._match_arm_trailing),
      '}'
    ),

    _match_arm_action: $ => choice(
      prec(1, $.if_statement),
      prec(1, $.for_statement),
      prec(1, $.match_statement),
      $._return_action,
      $._yield_action,
      'break',
      'continue',
      'unreachable',
      seq('defer', choice($.block, $._match_arm_action)),
      $._asm_body,
      $._variable_declaration_body,
      $._expression_without_block,
      prec(1, $.variant_init_expression)
    ),

    _match_arm_head: $ => seq(
      field('pattern', $.match_pattern),
      repeat(seq('|', field('pattern', $.match_pattern))),
      '=>'
    ),

    match_arm: $ => choice(
      prec(1, seq($._match_arm_head, field('body', $.block), optional(','))),
      seq($._match_arm_head, field('body', $._match_arm_action), ',')
    ),

    _match_arm_trailing: $ => alias(
      seq($._match_arm_head, field('body', $._match_arm_action)),
      $.match_arm
    ),

    match_pattern: $ => choice(
      $.variant_pattern,
      $._match_value_pattern
    ),

    _match_value_pattern: $ => choice(
      $.contextual_member,
      $.member_expression,
      $.identifier,
      $.integer_literal,
      $.char_literal,
      $.string_literal,
      $.boolean_literal,
      $.null_literal,
      seq('-', $.integer_literal),
      $.parenthesized_expression
    ),

    variant_pattern: $ => prec(2, seq(
      choice(
        $.contextual_member,
        $.member_expression,
        seq(choice($.identifier, $.member_expression), $.type_arguments),
        $.identifier
      ),
      choice(
        seq('(', commaSep($.match_binding), optional(','), ')'),
        seq('{', commaSep($.match_struct_binding), optional(','), '}')
      )
    )),

    match_binding: $ => seq(
      optional('mut'),
      field('name', $.identifier)
    ),

    match_struct_binding: $ => seq(
      optional('mut'),
      field('field', $.identifier),
      optional(seq(choice('=', ':'), optional('mut'), field('name', $.identifier)))
    ),

    _return_action: $ => prec.right(seq(
      'return',
      optional($.expression)
    )),

    return_statement: $ => seq(
      $._return_action,
      ';'
    ),

    _yield_action: $ => prec.right(seq(
      'yield',
      optional($.expression)
    )),

    yield_statement: $ => seq(
      $._yield_action,
      ';'
    ),

    break_statement: $ => seq('break', ';'),
    continue_statement: $ => seq('continue', ';'),
    unreachable_statement: $ => seq('unreachable', ';'),

    defer_statement: $ => seq(
      'defer',
      $.statement
    ),

    _asm_body: $ => seq(
      'asm',
      optional('volatile'),
      '{',
      repeat(choice(
        $.string_literal,
        ':',
        ',',
        seq($.string_literal, '(', $.expression, ')')
      )),
      '}'
    ),

    asm_statement: $ => seq(
      $._asm_body,
      ';'
    ),

    expression_statement: $ => seq(
      $.expression,
      ';'
    ),

    // Expressions
    expression: $ => choice(
      $._expression_without_block,
      $.variant_init_expression,
      $.block,
      $.if_statement,
      alias($._runtime_for, $.for_statement),
      $.const_block,
      $.match_statement,
    ),

    variant_init_expression: $ => choice(
      prec(-1, seq(
        choice(
          $.contextual_member,
          $.member_expression,
          $.identifier
        ),
        '{',
        commaSep($.variant_field_initializer),
        optional(','),
        '}'
      )),
      prec.dynamic(1, seq(
        choice($.identifier, $.member_expression),
        $.type_arguments,
        '{',
        commaSep($.variant_field_initializer),
        optional(','),
        '}'
      ))
    ),

    variant_field_initializer: $ => prec(2, seq(
      field('name', $.identifier),
      '=',
      field('value', $.expression)
    )),

    _expression_without_block: $ => choice(
      $.assignment_expression,
      $.binary_expression,
      $.unary_expression,
      $.cast_expression,
      $._postfix_expression,
    ),

    _postfix_expression: $ => choice(
      $.builtin_call_expression,
      $.call_expression,
      $.generic_call_expression,
      $.member_expression,
      $.index_expression,
      $.range_expression,
      $.slice_expression,
      $.contextual_member,
      $._primary_expression,
    ),

    assignment_expression: $ => prec.right(PREC.ASSIGN, seq(
      field('left', $.expression),
      field('operator', choice(
        '=', '+=', '-=', '*=', '/=', '%=', '&=', '|=', '^=', '<<=', '>>=',
        '+%=', '-%=', '*%=', '+|=', '-|=', '*|='
      )),
      field('right', $.expression)
    )),

    binary_expression: $ => binaryOperators(
      choice($._expression_without_block, $.if_statement, $.match_statement, $.const_block),
      choice('<', '<=', '>', '>=')
    ),

    unary_expression: $ => prec.right(PREC.UNARY, seq(
      field('operator', choice('!', '~', '-', '*', '&')),
      field('argument', $._expression_without_block)
    )),

    cast_expression: $ => choice(
      prec.left(PREC.CAST, seq(
        field('value', $._expression_without_block),
        field('operator', choice('cast', 'bitcast')),
        field('type', choice('_', $.type))
      )),
      prec.left(PREC.CAST, seq(
        field('value', $._expression_without_block),
        field('operator', 'mutcast')
      ))
    ),

    _builtin_member_path: $ => prec.left(PREC.FIELD + 1, seq(
      field('object', choice($.builtin_variable, alias($._builtin_member_path, $.member_expression))),
      '.',
      field('property', choice($.identifier, 'fn', 'mod', 'type'))
    )),

    builtin_call_expression: $ => prec(PREC.CALL + 1, seq(
      field('function', alias($._builtin_member_path, $.member_expression)),
      field('arguments', alias($._builtin_argument_list, $.argument_list))
    )),

    _builtin_argument_list: $ => seq(
      '(',
      commaSep(choice($.expression, $.type)),
      optional(','),
      ')'
    ),

    call_expression: $ => prec(PREC.CALL, seq(
      field('function', $._postfix_expression),
      optional('!'),
      field('arguments', $.argument_list)
    )),

    generic_call_expression: $ => prec.dynamic(1, seq(
      field('function', $._postfix_expression),
      optional('!'),
      field('type_arguments', $.type_arguments),
      field('arguments', $.argument_list)
    )),

    argument_list: $ => seq(
      '(',
      commaSep($.expression),
      optional(','),
      ')'
    ),

    member_expression: $ => choice(
      prec.left(PREC.FIELD, seq(
        field('object', $._postfix_expression),
        '.',
        field('property', choice($.identifier, 'fn', 'mod', 'type', $.integer_literal))
      )),
      seq(
        field('object', $._postfix_expression),
        field('type_arguments', $.type_arguments),
        '.',
        field('property', choice($.identifier, 'fn', 'mod', 'type', $.integer_literal))
      )
    ),

    contextual_member: $ => prec(PREC.POSTFIX, seq(
      '.',
      field('property', $.identifier)
    )),

    index_expression: $ => prec(PREC.POSTFIX, seq(
      field('target', $._postfix_expression),
      '[',
      field('index', $.expression),
      ']'
    )),

    range_expression: $ => prec(PREC.POSTFIX, seq(
      field('target', $._postfix_expression),
      '[',
      field('start', $.expression),
      ':',
      field('end', $.expression),
      ']'
    )),

    slice_expression: $ => prec(PREC.POSTFIX, seq(
      field('target', $._postfix_expression),
      '[',
      optional(field('start', $.expression)),
      '..',
      optional(field('end', $.expression)),
      ']'
    )),

    parenthesized_expression: $ => seq(
      '(',
      $.expression,
      ')'
    ),

    variadic_splice: $ => '...',

    tuple_literal: $ => choice(
      seq('(', ')'),
      seq('(', $.expression, ',', commaSep($.expression), optional(','), ')')
    ),

    _primary_expression: $ => choice(
      $.variadic_splice,
      $.parenthesized_expression,
      $.tuple_literal,
      $.builtin_type_ref,
      $.identifier,
      $.builtin_type,
      $.builtin_variable,
      $.flag_reference,
      $.integer_literal,
      $.float_literal,
      $.string_literal,
      $.char_literal,
      $.boolean_literal,
      $.null_literal,
      $.tuple_or_array_literal,
      $.aggregate_literal,
    ),

    tuple_or_array_literal: $ => seq(
      '[',
      commaSep($.expression),
      optional(','),
      ']'
    ),

    aggregate_literal: $ => seq(
      '.{',
      commaSep($.variant_field_initializer),
      optional(','),
      '}'
    ),

    // Types
    type: $ => choice(
      'type',
      '_',
      $.never_type,
      $.primitive_type,
      $.sized_primitive_type,
      $.tuple_type,
      $.pointer_type,
      $.many_pointer_type,
      $.array_type,
      $.function_type,
      $.named_type,
      $.builtin_type_ref
    ),

    never_type: $ => '!',

    tuple_type: $ => seq(
      '(',
      commaSep($.type),
      optional(','),
      ')'
    ),

    primitive_type: $ => choice(
      $.builtin_type,
      $.generic_type_marker,
    ),

    sized_primitive_type: $ => seq(
      $.generic_type_marker,
      '<',
      field('width', $._const_type_argument),
      '>'
    ),

    builtin_type: $ => token(choice(
      'opaque',
      'never',
      'bool',
      'usize',
      'isize',
      'Self',
      'f16',
      'f32',
      'f64',
      /u[1-9][0-9]*/,
      /i[1-9][0-9]*/,
    )),

    generic_type_marker: $ => choice('u', 'i', 'f'),

    pointer_type: $ => prec.right(seq(
      optional('?'),
      '*',
      repeat(choice('mut', 'volatile')),
      $.type
    )),

    many_pointer_type: $ => prec.right(seq(
      optional('?'),
      '[',
      '*',
      ']',
      repeat(choice('mut', 'volatile')),
      $.type
    )),

    array_type: $ => prec.right(seq(
      '[',
      optional(choice('_', $.expression)),
      ']',
      repeat(choice('mut', 'volatile')),
      $.type
    )),

    function_type: $ => prec.right(seq(
      optional($.attribute_list),
      'fn',
      '(',
      commaSep(choice($.type, '...')),
      optional(','),
      ')',
      optional(field('return_type', $.type))
    )),

    named_type: $ => prec.right(seq(
      $.dotted_identifier,
      optional($.type_arguments)
    )),

    builtin_type_ref: $ => prec(2, seq(
      field('builtin', $.builtin_variable),
      '.',
      field('member', choice($.identifier, alias('type', $.identifier))),
      optional(seq('(', choice($.type, $.expression), ')'))
    )),

    // Identifiers & primitives
    dotted_identifier: $ => prec.left(PREC.POSTFIX, seq(
      $.identifier,
      repeat(seq('.', $.identifier))
    )),

    identifier: $ => /[A-Za-z_][A-Za-z0-9_]*/,

    builtin_variable: $ => token(choice(
      '@of',
      '@va',
      '@src',
      '@syn',
      '@diag',
      '@rt',
      '@atomic',
    )),

    flag_reference: $ => /#[A-Za-z_][A-Za-z0-9_]*(\.[A-Za-z0-9_]+)*/,

    // Literals
    integer_literal: $ => token(choice(
      /0[xX][0-9A-Fa-f](_?[0-9A-Fa-f])*/,
      /0[oO][0-7](_?[0-7])*/,
      /0[bB][01](_?[01])*/,
      /[0-9](_?[0-9])*/
    )),

    float_literal: $ => token(choice(
      /(?:0[xX][0-9A-Fa-f](?:_?[0-9A-Fa-f])*(?:\.[0-9A-Fa-f](?:_?[0-9A-Fa-f])*)?[pP][+-]?[0-9](?:_?[0-9])*|[0-9](?:_?[0-9])*(?:\.[0-9](?:_?[0-9])*)?[eE][+-]?[0-9](?:_?[0-9])*|[0-9](?:_?[0-9])*\.[0-9](?:_?[0-9])*)(?:~?[fF]?|[fF]?~?)/,
      /[0-9](?:_?[0-9])*(?:[fF]~?|~[fF]?)/,
      /[0-9]+\.[0-9]+(?:~?[fF]?|[fF]?~?)/
    )),

    string_literal: $ => seq(
      choice('c"', '"'),
      repeat(choice(
        alias($._escape_sequence_immediate, $.escape_sequence),
        token.immediate(prec(1, /[^"\\]+/))
      )),
      token.immediate('"')
    ),

    char_literal: $ => seq(
      "'",
      choice(
        alias($._escape_sequence_immediate, $.escape_sequence),
        token.immediate(/[^'\\\n]/)
      ),
      token.immediate("'")
    ),

    _escape_sequence_immediate: $ => token.immediate(seq(
      '\\',
      choice(
        /x[0-9A-Fa-f]{1,2}/,
        /./
      )
    )),

    boolean_literal: $ => choice('true', 'false'),

    null_literal: $ => 'null',
  }
});

function commaSep(rule) {
  return optional(commaSep1(rule));
}

function commaSep1(rule) {
  return seq(rule, repeat(seq(',', rule)));
}

function sep1(rule, separator) {
  return seq(rule, repeat(seq(separator, rule)));
}

function binaryOperators(operand, relational) {
  const table = [
    [PREC.LOGICAL_OR, '||'],
    [PREC.LOGICAL_AND, '&&'],
    [PREC.BIT_OR, '|'],
    [PREC.BIT_XOR, '^'],
    [PREC.BIT_AND, '&'],
    [PREC.EQUALITY, choice('==', '!=')],
    [PREC.RELATIONAL, relational],
    [PREC.SHIFT, choice('<<', alias(seq('>', token.immediate('>')), '>>'))],
    [PREC.ADD, choice('+', '-', '+%', '-%', '+|', '-|')],
    [PREC.MUL, choice('*', '*%', '*|', '/', '%')],
  ];
  return choice(...table.map(([precedence, op]) =>
    prec.left(precedence, seq(field('left', operand), field('operator', op), field('right', operand)))
  ));
}
