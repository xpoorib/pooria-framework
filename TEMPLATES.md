# Templates

`Template.render(template, context)` replaces `{{key}}` markers with `to_text(context[key])` and HTML-escapes each interpolated value. Template markup is trusted source; values are encoded for HTML text. No template source is evaluated as POORIA code.

Not implemented: inheritance/layouts, include/component directives, conditionals, loops, cache, raw/unescaped output, contextual attribute/URL/JavaScript escaping, missing-variable diagnostics, or template file loading. This is a safe interpolation helper, not a complete template engine.