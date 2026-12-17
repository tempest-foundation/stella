; ==============================================================================
; Comments
; ==============================================================================

(comment) @comment

; ==============================================================================
; Strings & Characters
; ==============================================================================

(string_literal) @string
(char_literal) @string
(escape_sequence) @string.escape

; ==============================================================================
; Attributes
; ==============================================================================

(attribute_list
  [ "$[" "$" "]" ] @punctuation.bracket)

(attribute
  "!" @operator)

(attribute
  name: (dotted_identifier) @attribute)

; ==============================================================================
; Declarations & Names
; ==============================================================================

; Scoped declaration prefixes (overridden below for leaf names)
(scoped_identifier
  (identifier) @variable)

; Modules
(mod_declaration
  name: (dotted_identifier (identifier) @variable))

; Functions & Macros
(function_declaration
  name: (identifier) @function)

(function_declaration
  name: (scoped_identifier
    name: (_) @function))

(macro_declaration
  name: (identifier) @function)

(macro_declaration
  name: (scoped_identifier
    name: (_) @function))

; Types (struct, union, enum, trait, impl)
(struct_declaration
  name: (identifier) @type)

(struct_declaration
  name: (scoped_identifier
    name: (_) @type))

(union_declaration
  name: (identifier) @type)

(union_declaration
  name: (scoped_identifier
    name: (_) @type))

(enum_declaration
  name: (identifier) @type)

(enum_declaration
  name: (scoped_identifier
    name: (_) @type))

(trait_declaration
  name: (identifier) @type)

(trait_declaration
  name: (scoped_identifier
    name: (_) @type))

(trait_member
  name: (identifier) @function)

(impl_declaration
  trait: (named_type) @type
  type: (type) @type)

(impl_declaration
  type: (type) @type)

(type_binding_declaration
  name: (identifier) @type)

(type_binding_declaration
  name: (scoped_identifier
    name: (_) @type))

(type_parameter
  name: (identifier) @type)

(enum_member
  name: (identifier) @constant)

(enum_variant_field
  name: (identifier) @property
  type: (type) @type)

(match_binding
  name: (identifier) @variable)

(match_struct_binding
  field: (identifier) @property)

(match_struct_binding
  name: (identifier) @variable)

; Variables & Parameters
(variable_declaration
  name: (identifier) @variable)

(variable_declaration
  name: (scoped_identifier
    name: (_) @variable))

(parameter
  name: (identifier) @variable.parameter)

(struct_member
  name: (identifier) @property)

; Imports
(import_declaration
  path: (dotted_identifier (identifier) @variable))

; ==============================================================================
; Members, Namespaces & Properties
; ==============================================================================

(member_expression
  property: (identifier) @property)

(member_expression
  object: (identifier) @variable)

(member_expression
  object: (member_expression
    property: (identifier) @variable))

(contextual_member
  property: (identifier) @property)

(variant_field_initializer
  name: (identifier) @property)

; ==============================================================================
; Function Calls
; ==============================================================================

(call_expression
  function: (identifier) @function)

(call_expression
  function: (member_expression
    property: (identifier) @function.method))

(generic_call_expression
  function: (identifier) @function)

(generic_call_expression
  function: (member_expression
    property: (identifier) @function.method))

(call_expression
  "!" @function)

(call_expression
  function: (member_expression)
  "!" @function.method)

(generic_call_expression
  "!" @function)

(generic_call_expression
  function: (member_expression)
  "!" @function.method)

; ==============================================================================
; Builtins & Define References
; ==============================================================================

(builtin_variable) @variable.special
(flag_reference) @variable.special

(builtin_type_ref
  builtin: (builtin_variable) @variable.special
  member: (identifier) @type.builtin)

(member_expression
  object: (builtin_variable) @variable.special
  property: (_) @function.builtin)

(member_expression
  object: (member_expression
    object: (builtin_variable) @variable.special
    property: (_) @variable.special)
  property: (_) @function.builtin)

(builtin_call_expression
  function: (member_expression
    object: (builtin_variable) @variable.special
    property: (_) @function.builtin))

(builtin_call_expression
  function: (member_expression
    object: (member_expression
      object: (builtin_variable) @variable.special
      property: (_) @variable.special)
    property: (_) @function.builtin))

; ==============================================================================
; Types
; ==============================================================================

((builtin_type) @variable.language.this
  (#eq? @variable.language.this "Self"))

(builtin_type) @type.builtin
(never_type) @type.builtin
(generic_type_marker) @type.builtin
"type" @type.builtin

(named_type
  (dotted_identifier
    (identifier) @type))

(named_type
  (dotted_identifier
    (identifier) @variable
    .
    (identifier) @type))

; ==============================================================================
; Literals & Constants
; ==============================================================================

(integer_literal) @number
(float_literal) @number

(boolean_literal) @boolean
(null_literal) @constant.builtin

; ==============================================================================
; Keywords & Storage Modifiers
; ==============================================================================

[
  "if"
  "else"
  "for"
  "return"
  "yield"
  "unreachable"
  "break"
  "continue"
  "defer"
  "match"
] @keyword

"import" @keyword

[
  "pub"
  "export"
  "extern"
  "const"
  "let"
  "mut"
  "static"
  "thread_local"
] @keyword

[
  "fn"
  "macro"
  "mod"
  "struct"
  "union"
  "enum"
  "trait"
  "impl"
] @keyword

[
  "asm"
  "volatile"
  "cast"
  "bitcast"
  "mutcast"
] @keyword

; ==============================================================================
; Operators
; ==============================================================================

(binary_expression
  operator: _ @operator)

(unary_expression
  operator: _ @operator)

(assignment_expression
  operator: _ @operator)

(cast_expression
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
] @punctuation.delimiter

"." @punctuation.delimiter

"..." @punctuation.special

(const_block "const" @keyword.control)
(const_module_block "const" @keyword.control)
(conditional_declaration "const" @keyword.control)
(if_statement "const" @keyword.control)
(for_statement "const" @keyword.control)
