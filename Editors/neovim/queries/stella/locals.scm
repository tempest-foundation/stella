[
  (source_file)
  (block)
  (mod_declaration)
  (function_declaration)
  (macro_declaration)
  (trait_declaration)
  (impl_declaration)
  (for_statement)
  (if_statement)
  (match_arm)
] @local.scope

(function_declaration
  name: (identifier) @local.definition.function)

(function_declaration
  name: (scoped_identifier
    name: (identifier) @local.definition.function))

(macro_declaration
  name: (identifier) @local.definition.macro)

(macro_declaration
  name: (scoped_identifier
    name: (identifier) @local.definition.macro))

(struct_declaration
  name: (identifier) @local.definition.type)

(struct_declaration
  name: (scoped_identifier
    name: (identifier) @local.definition.type))

(union_declaration
  name: (identifier) @local.definition.type)

(union_declaration
  name: (scoped_identifier
    name: (identifier) @local.definition.type))

(enum_declaration
  name: (identifier) @local.definition.type)

(enum_declaration
  name: (scoped_identifier
    name: (identifier) @local.definition.type))

(trait_declaration
  name: (identifier) @local.definition.type)

(trait_declaration
  name: (scoped_identifier
    name: (identifier) @local.definition.type))

(type_binding_declaration
  name: (identifier) @local.definition.type)

(type_binding_declaration
  name: (scoped_identifier
    name: (identifier) @local.definition.type))

(type_parameter
  name: (identifier) @local.definition.type)

(parameter
  name: (identifier) @local.definition.parameter)

(variable_declaration
  name: (identifier) @local.definition.var)

(variable_declaration
  name: (scoped_identifier
    name: (identifier) @local.definition.var))

(match_binding
  name: (identifier) @local.definition.var)

(match_struct_binding
  name: (identifier) @local.definition.var)

(identifier) @local.reference
