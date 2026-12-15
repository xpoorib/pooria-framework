# Synchronous request pipeline; middleware receives (request, next). The
# runtime is single-threaded, so an explicit context stack avoids needing
# captured closures for the continuation callback.
use Collections.

let active_contexts as List[Any] be [].

type PipelineFrame { stack as List[Func], index as Int, request as Any, terminal as Func }

function continue_pipeline() as Any
  if len(active_contexts) == 0 then
    raise "Middleware continuation called outside a pipeline.".
  end
  let frame as PipelineFrame be active_contexts[len(active_contexts) - 1].
  return invoke(frame.stack, frame.index, frame.request, frame.terminal).
end

function invoke(stack as List[Func], index as Int, request as Any, terminal as Func) as Any
  let position as Int be 0.
  for item in stack do
    if position == index then
      let current as Func be item.
      Collections.push(active_contexts, PipelineFrame{stack: stack, index: index + 1, request: request, terminal: terminal}).
      attempt
        let result be current(request, continue_pipeline).
        Collections.pop(active_contexts).
        return result.
      rescue problem as Error
        Collections.pop(active_contexts).
        raise problem.
      end
    end
    set position to position + 1.
  end
  return terminal(request).
end

function run(stack as List[Func], request as Any, terminal as Func) as Any
  return invoke(stack, 0, request, terminal).
end

function append(stack as List[Func], middleware as Func) as List[Func]
  Collections.push(stack, middleware).
  return stack.
end
