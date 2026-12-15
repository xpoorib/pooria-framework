# Small safe text-template interpolation. Authored template markup is trusted;
# values are HTML-escaped. No code execution, raw escape, inheritance or cache.
use Strings.
use Collections.
use "Security".

function render(template as Text, context as Map[Text, Any]) as Text
  let output as Text be template.
  let keys be Collections.keys(context).
  for item in keys do
    let key as Text be item.
    let marker as Text be "{{" + key + "}}".
    let value as Text be to_text(context[key]).
    set output to Strings.replace(output, marker, Security.escape_html(value)).
  end
  return output.
end
