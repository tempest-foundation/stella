[
  (block)
  (mod_declaration)
  (struct_declaration)
  (union_declaration)
  (enum_declaration)
  (trait_declaration)
  (impl_declaration)
  (match_statement)
  (const_module_block)
  (conditional_declaration)
  (parameter_list)
  (argument_list)
  (tuple_or_array_literal)
  (aggregate_literal)
  (variant_init_expression)
] @indent.begin

[
  "}"
  ")"
  "]"
] @indent.branch

[
  "}"
  ")"
  "]"
] @indent.end

(comment) @indent.auto
(string_literal) @indent.ignore
