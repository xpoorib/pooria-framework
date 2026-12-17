# HTTP response value and safe constructors.
use "Native".
use Collections.

type Response { status as Int, headers as List[Text], body as Text }

function text(body as Text) as Response
  return Response{status: 200, headers: ["Content-Type: text/plain; charset=utf-8"], body: body}.
end

function html(body as Text) as Response
  return Response{status: 200, headers: ["Content-Type: text/html; charset=utf-8"], body: body}.
end

function json(value as Any) as Response
  return Response{status: 200, headers: ["Content-Type: application/json; charset=utf-8"], body: Native.pf_json_stringify(value)}.
end

function status(code as Int, body as Text) as Response
  return Response{status: code, headers: ["Content-Type: text/plain; charset=utf-8"], body: body}.
end

function with_header(response as Response, header as Text) as Response
  Collections.push(response.headers, header).
  return response.
end
