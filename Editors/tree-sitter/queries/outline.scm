(mod_declaration
  name: (_) @name) @item

(function_declaration
  name: (_) @name) @item

(macro_declaration
  name: (_) @name) @item

(struct_declaration
  name: (_) @name) @item

(union_declaration
  name: (_) @name) @item

(enum_declaration
  name: (_) @name) @item

(trait_declaration
  name: (_) @name) @item

(impl_declaration
  trait: (_)? @context
  type: (_) @name) @item
