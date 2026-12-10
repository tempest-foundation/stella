#!/bin/sh

find . \
  -path '*/.git' -prune -o \
  -path '*/build' -prune -o \
  -type f \( \
    -name '*.sl' -o -name '*.cpp' -o -name '*.hpp' -o \
    -name '*.c' -o -name '*.h' -o -name '*.s' -o \
    -name '*.sh' -o -name '*.py' -o -name '*.js' -o \
    -name '*.json' -o -name '*.toml' -o -name '*.scm' -o \
    -name '*.md' -o -name '*.txt' -o -name '*.cmake' -o \
    -name '*.svg' -o -name '*.yaml' -o \
    -name 'CMakeLists.txt' -o -name '.gitignore' -o \
    -name '.editorconfig' -o -name '.clang-format' \
  \) -exec perl -0777 -ne '
    next unless length($_) > 0;
    if ($_ !~ /(?<!\n)\n\z/) {
      s/\n*\z/\n/;
      open my $out, ">:raw", $ARGV or die "$ARGV: $!";
      print $out $_;
      close $out;
    }
  ' {} +
