; ==============================================================================
; Comments
; ==============================================================================

(comment) @comment

((comment) @comment.documentation
  (#lua-match? @comment.documentation "^///"))

; ==============================================================================
; Strings & Characters
; ==============================================================================

(string_literal) @string
(char_literal) @character
(escape_sequence) @string.escape

; ==============================================================================
; Identifiers & Defaults
; ==============================================================================

((identifier) @variable
  (#set! priority 95))

((identifier) @variable.builtin
  (#eq? @variable.builtin "self"))

((identifier) @constant
  (#lua-match? @constant "^[A-Z][A-Z0-9_]+$"))

; ==============================================================================
; Declarations & Names
; ==============================================================================

; Scoped declaration prefixes (overridden below for leaf names)
(scoped_identifier
  (identifier) @module)

; Modules & Imports
(mod_declaration
  name: (dotted_identifier
    (identifier) @module))

(import_declaration
  path: (dotted_identifier
    (identifier) @module))

; Functions & Macros
(function_declaration
  name: (identifier) @function)

(function_declaration
  name: (scoped_identifier
    name: (_) @function))

(macro_declaration
  name: (identifier) @function.macro)

(macro_declaration
  name: (scoped_identifier
    name: (_) @function.macro))

; Types (struct, union, enum, trait, impl, type bindings)
(struct_declaration
  name: (identifier) @type.definition)

(struct_declaration
  name: (scoped_identifier
    name: (_) @type.definition))

(union_declaration
  name: (identifier) @type.definition)

(union_declaration
  name: (scoped_identifier
    name: (_) @type.definition))

(enum_declaration
  name: (identifier) @type.definition)

(enum_declaration
  name: (scoped_identifier
    name: (_) @type.definition))

(trait_declaration
  name: (identifier) @type.definition)

(trait_declaration
  name: (scoped_identifier
    name: (_) @type.definition))

(trait_member
  "fn"
  name: (identifier) @function.method)

(trait_member
  "macro"
  name: (identifier) @function.macro)

(impl_declaration
  trait: (named_type) @type
  type: (type) @type)

(impl_declaration
  type: (type) @type)

(type_binding_declaration
  name: (identifier) @type.definition)

(type_binding_declaration
  name: (scoped_identifier
    name: (_) @type.definition))

(type_parameter
  name: (identifier) @type)

(enum_member
  name: (identifier) @constant)

(enum_variant_field
  name: (identifier) @variable.member
  type: (type) @type)

(match_binding
  name: (identifier) @variable)

(match_struct_binding
  field: (identifier) @variable.member)

(match_struct_binding
  name: (identifier) @variable)

; Variables, Parameters & Fields
(variable_declaration
  name: (identifier) @variable)

(variable_declaration
  name: (scoped_identifier
    name: (_) @variable))

(parameter
  name: (identifier) @variable.parameter)

((parameter
  name: (identifier) @variable.builtin)
  (#eq? @variable.builtin "self"))

(parameter
  name: "Self" @variable.builtin)

(struct_member
  name: (identifier) @variable.member)

; ==============================================================================
; Members, Namespaces & Properties
; ==============================================================================

(member_expression
  property: (identifier) @variable.member)

(contextual_member
  property: (identifier) @variable.member)

((contextual_member
  property: (identifier) @constant)
  (#lua-match? @constant "^[A-Z]"))

(variant_field_initializer
  name: (identifier) @variable.member)

; ==============================================================================
; Function & Macro Calls
; ==============================================================================

(call_expression
  function: (identifier) @function.call)

(call_expression
  function: (member_expression
    property: (identifier) @function.method.call))

(generic_call_expression
  function: (identifier) @function.call)

(generic_call_expression
  function: (member_expression
    property: (identifier) @function.method.call))

(call_expression
  function: (identifier) @function.macro
  "!" @function.macro)

(call_expression
  function: (member_expression
    property: (identifier) @function.macro)
  "!" @function.macro)

(generic_call_expression
  function: (identifier) @function.macro
  "!" @function.macro)

(generic_call_expression
  function: (member_expression
    property: (identifier) @function.macro)
  "!" @function.macro)

; ==============================================================================
; Builtins & Flag References
; ==============================================================================

(builtin_variable) @variable.builtin
(flag_reference) @constant.macro

(builtin_type_ref
  builtin: (builtin_variable) @variable.builtin
  member: (identifier) @type.builtin)

(member_expression
  object: (builtin_variable) @variable.builtin
  property: (_) @function.builtin)

(member_expression
  object: (member_expression
    object: (builtin_variable) @variable.builtin
    property: (_) @variable.builtin)
  property: (_) @function.builtin)

(builtin_call_expression
  function: (member_expression
    object: (builtin_variable) @variable.builtin
    property: (_) @function.builtin))

(builtin_call_expression
  function: (member_expression
    object: (member_expression
      object: (builtin_variable) @variable.builtin
      property: (_) @variable.builtin)
    property: (_) @function.builtin))

; ==============================================================================
; Types
; ==============================================================================

(builtin_type) @type.builtin

((builtin_type) @variable.builtin
  (#eq? @variable.builtin "Self"))

(never_type) @type.builtin
(generic_type_marker) @type.builtin
"type" @type.builtin

(named_type
  (dotted_identifier
    (identifier) @module))

(named_type
  (dotted_identifier
    (identifier) @type .))

; ==============================================================================
; Literals & Constants
; ==============================================================================

(integer_literal) @number
(float_literal) @number.float
(boolean_literal) @boolean
(null_literal) @constant.builtin

; ==============================================================================
; Keywords
; ==============================================================================

[
  "fn"
  "macro"
] @keyword.function

[
  "struct"
  "union"
  "enum"
  "trait"
  "impl"
] @keyword.type

[
  "pub"
  "export"
  "extern"
  "const"
  "mut"
  "static"
  "thread_local"
  "volatile"
] @keyword.modifier

[
  "let"
  "mod"
  "asm"
  "defer"
] @keyword

"import" @keyword.import

[
  "if"
  "else"
  "match"
] @keyword.conditional

[
  "for"
  "break"
  "continue"
] @keyword.repeat

[
  "return"
  "yield"
] @keyword.return

"unreachable" @keyword.exception

[
  "cast"
  "bitcast"
  "mutcast"
] @keyword.operator

(const_block
  "const" @keyword.conditional)

(const_module_block
  "const" @keyword)

(conditional_declaration
  "const" @keyword.conditional)

(if_statement
  "const" @keyword.conditional)

(for_statement
  "const" @keyword.repeat)

; ==============================================================================
; Operators
; ==============================================================================

(binary_expression
  operator: _ @operator)

(unary_expression
  operator: _ @operator)

(assignment_expression
  operator: _ @operator)

(pointer_type
  "?" @operator)

(pointer_type
  "*" @operator)

(many_pointer_type
  "?" @operator)

(many_pointer_type
  "*" @operator)

(match_arm
  "=>" @operator)

(slice_expression
  ".." @operator)

; ==============================================================================
; Punctuation & Delimiters
; ==============================================================================

[
  "("
  ")"
  "["
  "]"
  "{"
  "}"
] @punctuation.bracket

[
  ";"
  ","
  ":"
  "."
] @punctuation.delimiter

"..." @punctuation.special

; ==============================================================================
; Attributes (placed after keywords so keyword segments like $fn.pure stay @attribute)
; ==============================================================================

(attribute_list
  [ "$[" "$" "]" ] @punctuation.special)

(attribute
  "!" @operator)

(attribute
  name: (dotted_identifier) @attribute
  (#set! priority 110))

(attribute
  name: (dotted_identifier
    (_) @attribute)
  (#set! priority 110))
