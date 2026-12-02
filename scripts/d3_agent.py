"""D3 agent: helper injected by the Pharo trace collector into the debugged Python program.

It is executed once, through a DAP 'evaluate' request, by DAPTraceCollector (see
PythonLanguage class>>agentInstallExpressionForProject:), then called once per stop with
`sys.modules["_d3_agent"].step(locals(), globals(), request)`.

What it does, without ever running user code (no property, no __getitem__ or __repr__ written
in Python, no write in the program namespaces):

- reads values: an expression made of names, attributes, subscripts and constants is resolved by
  looking into the namespaces and the instance dictionaries, never by evaluating it;
- describes values: {"class", "hash" (id), "value"}, "value" being a structural representation
  that does not depend on memory addresses, so that two runs can be compared;
- finds the receiver and the arguments of a frame;
- records the calls to native code (Python >= 3.12, sys.monitoring CALL events), which have no
  frame and are invisible to the debugger, and the calls to Python functions of the files where
  the debugger never stops (threading.py, queue.py...);
- reads, when a frame returns, the targets of the statement it was executing: the debugger only
  stops again in the caller, too late to read the locals of the returning frame.

The adapter suspends the program inside its own sys.monitoring callbacks: while the agent runs,
no event is raised, so the debugger never stops inside the agent nor inside what it calls.
"""
import _thread
import ast
import builtins
import json
import sys
import types

_MISSING = object()

# configured by install()
_ROOT = ""
_SCOPE = "projectAndLibraries"
_BASE_DEPTH = 0
_MON = None
_TOOL = None
_THREAD = None       # the thread of the debuggee: the threads of debugpy are ignored

_buf = []            # events since the last stop: (kind, code, offset, a, b, depth, hidden), kind being
                     # "native" (a: callee, b: arg0), "python" (a: frame name) or "yield" (a: value, b: frame id)
_watches = {}        # frame -> (watch id, [expressions]) read when the frame returns
_late = {}           # watch id -> {expression: value}
_tracked = {}        # frame -> frame id of the adapter, for the frames whose return value is wanted
_returned = {}       # frame id -> value returned
_generators = {}     # generator frame -> frame id of the adapter, whose yields are recorded
_GENERATOR_FLAGS = 0x20 | 0x80 | 0x200  # CO_GENERATOR, CO_COROUTINE, CO_ASYNC_GENERATOR
_codes = {}          # code -> traced?
_hidden_codes = {}
_positions = {}
_pyinit = {}
_parsed = {}         # expression -> ast or None

_PYFN = (types.FunctionType, types.MethodType)
_DESC = (types.MethodDescriptorType, types.WrapperDescriptorType, types.ClassMethodDescriptorType)
_SCALARS = (bool, int, float, complex)
_CONTAINERS = (list, tuple, set, frozenset, dict)
_MAX_TEXT = 200
_MAX_ITEMS = 10

try:
    from _pydevd_bundle.pydevd_dont_trace_files import DONT_TRACE as _DONT_TRACE
except Exception:
    _DONT_TRACE = {}


class _Raw:
    """Its repr is its text: the 'clipboard' evaluation answers the JSON as is."""
    __slots__ = ("text",)

    def __init__(self, text):
        self.text = text

    def __repr__(self):
        return self.text


class _Unreadable(Exception):
    pass


# ---------------------------------------------------------------------------- values

def _short(text):
    return text if len(text) <= _MAX_TEXT else text[:_MAX_TEXT - 3] + "..."


def _type_name(o):
    return type(o).__qualname__


def structure(o, depth=0):
    """Structural representation of o: no memory address, no user code run.
    Builtin values are shown as Python literals; other objects as Class(attribute=value, ...)
    from their instance dictionary."""
    t = type(o)
    if o is None or t in _SCALARS:
        return repr(o)
    if t is str or t is bytes:
        return _short(repr(o))
    if t in (types.FunctionType, types.BuiltinFunctionType, types.MethodType):
        return "<" + t.__name__ + " " + getattr(o, "__qualname__", "?") + ">"
    if t is types.ModuleType:
        return "<module " + o.__name__ + ">"
    if isinstance(o, type):
        return "<class " + o.__qualname__ + ">"
    if depth >= 2:
        return "<" + t.__qualname__ + ">"
    if t in _CONTAINERS:
        if t is dict:
            items = [structure(k, depth + 1) + ": " + structure(v, depth + 1)
                     for k, v in list(o.items())[:_MAX_ITEMS]]
            text = "{" + ", ".join(items) + (", ..." if len(o) > _MAX_ITEMS else "") + "}"
        else:
            items = [structure(e, depth + 1) for e in list(o)[:_MAX_ITEMS]]
            if t in (set, frozenset):
                items.sort()  # the iteration order of a set depends on the run (hash seed)
            more = ", ..." if len(o) > _MAX_ITEMS else ""
            if t is list:
                text = "[" + ", ".join(items) + more + "]"
            elif t is tuple:
                text = "(" + ", ".join(items) + ("," if len(items) == 1 else "") + more + ")"
            else:
                text = t.__name__ + "({" + ", ".join(items) + more + "})"
        return _short(text)
    if isinstance(o, BaseException):
        return _short(t.__qualname__ + structure(o.args, depth + 1))
    if t in _SAFE_REPR_TYPES or t.__module__ in _SAFE_REPR_MODULES:
        return _short(repr(o))  # scalar types implemented in C: their repr runs no user code
    attributes = dict(_instance_dict(o) or {})
    attributes.update(_slot_values(o))
    if not attributes and _instance_dict(o) is None and not any("__slots__" in k.__dict__ for k in t.__mro__):
        return "<" + t.__qualname__ + ">"
    items = [str(k) + "=" + structure(v, depth + 1) for k, v in list(attributes.items())[:_MAX_ITEMS]]
    return _short(t.__qualname__ + "(" + ", ".join(items) + ")")


_SAFE_REPR_TYPES = (range, slice, bytearray)
_SAFE_REPR_MODULES = ("datetime", "decimal")


def _slot_values(o):
    """The values of the __slots__ of o, read through their C member descriptors"""
    values = {}
    for klass in type(o).__mro__:
        slots = klass.__dict__.get("__slots__", ())
        for name in (slots,) if isinstance(slots, str) else slots:
            descriptor = klass.__dict__.get(name)
            if type(descriptor) is types.MemberDescriptorType and name not in values:
                try:
                    values[name] = descriptor.__get__(o, type(o))
                except AttributeError:
                    pass  # slot not set
    return values


def _instance_dict(o):
    try:
        d = object.__getattribute__(o, "__dict__")
    except Exception:
        return None
    return d if type(d) is dict else None


def describe(o):
    return {"class": _type_name(o), "hash": str(id(o)), "value": structure(o)}


# ---------------------------------------------------------------------------- safe reads

def _parse(expression):
    if expression not in _parsed:
        try:
            _parsed[expression] = ast.parse(expression, mode="eval").body
        except SyntaxError:
            _parsed[expression] = None
    return _parsed[expression]


def _lookup(name, local_ns, global_ns):
    if name in local_ns:
        return local_ns[name]
    if name in global_ns:
        return global_ns[name]
    b = global_ns.get("__builtins__", builtins)
    b = b if isinstance(b, dict) else getattr(b, "__dict__", {})
    if name in b:
        return b[name]
    raise KeyError(name)


def _attribute(o, name):
    """o.name, without calling a descriptor written in Python (property...)."""
    for klass in type(o).__mro__:
        if name in klass.__dict__:
            descriptor = klass.__dict__[name]
            getter = getattr(type(descriptor), "__get__", None)
            if getter is not None and isinstance(getter, types.FunctionType) or isinstance(descriptor, property):
                raise _Unreadable("property")
            if hasattr(type(descriptor), "__set__") and getter is not None:
                # data descriptor implemented in C (slot, getset): safe
                return descriptor.__get__(o, type(o))
            break
    attributes = _instance_dict(o)
    if attributes is not None and name in attributes:
        return attributes[name]
    if isinstance(o, type):
        for klass in o.__mro__:
            if name in klass.__dict__:
                value = klass.__dict__[name]
                return value.__func__ if isinstance(value, (staticmethod, classmethod)) else value
    if type(o) is types.ModuleType:
        raise KeyError(name)
    for klass in type(o).__mro__:
        if name in klass.__dict__:
            value = klass.__dict__[name]
            if not hasattr(type(value), "__get__"):
                return value  # plain class attribute
            raise _Unreadable("descriptor")
    raise KeyError(name)


def _item(o, key):
    """o[key] for the builtin containers only: a __getitem__ written in Python is not run."""
    if isinstance(o, dict):
        if key in o:
            return dict.__getitem__(o, key)
        raise KeyError(key)
    getitem = getattr(type(o), "__getitem__", None)
    if getitem is None or isinstance(getitem, types.FunctionType):
        raise _Unreadable("__getitem__")
    return o[key]


def _resolve(node, local_ns, global_ns):
    if isinstance(node, ast.Name):
        return _lookup(node.id, local_ns, global_ns)
    if isinstance(node, ast.Constant):
        return node.value
    if isinstance(node, ast.Attribute):
        return _attribute(_resolve(node.value, local_ns, global_ns), node.attr)
    if isinstance(node, ast.Subscript):
        return _item(_resolve(node.value, local_ns, global_ns), _resolve(node.slice, local_ns, global_ns))
    if isinstance(node, ast.UnaryOp) and isinstance(node.op, ast.USub) and isinstance(node.operand, ast.Constant):
        return -node.operand.value
    if isinstance(node, ast.Tuple):
        return tuple(_resolve(e, local_ns, global_ns) for e in node.elts)
    raise _Unreadable(type(node).__name__)


def read(expression, local_ns, global_ns):
    """Describe the value of expression, or answer {"missing": true} if it has no value yet,
    {"unreadable": reason} if reading it would run user code."""
    node = _parse(expression)
    if node is None:
        return {"unreadable": "syntax"}
    try:
        return describe(_resolve(node, local_ns, global_ns))
    except _Unreadable as e:
        return {"unreadable": str(e)}
    except (KeyError, IndexError, AttributeError, TypeError):
        return {"missing": True}
    except Exception as e:
        return {"unreadable": type(e).__name__}


# ---------------------------------------------------------------------------- frames

def _depth(f):
    """Depth of f counted like the adapter: without the frames of debugpy and of the agent."""
    n = 0
    while f is not None:
        fn = f.f_code.co_filename
        if not (fn.startswith("<") or "/debugpy/" in fn):
            n += 1
        f = f.f_back
    return n


def _find_frame(name, line, global_ns):
    f = sys._getframe(1)
    while f is not None:
        if f.f_code.co_name == name and f.f_lineno == line and f.f_globals is global_ns:
            return f
        f = f.f_back
    return None


def _module_of(global_ns):
    module = sys.modules.get(global_ns.get("__name__"))
    if module is not None and getattr(module, "__dict__", None) is global_ns:
        return module
    return None


def receiver(f):
    """The object receiving the call of frame f: self (or cls) for a method, the class of a
    static method, the module for a function or the code of a module."""
    code = f.f_code
    local_ns = f.f_locals
    if code.co_name != "<module>":
        if code.co_argcount > 0 and code.co_varnames[0] in ("self", "cls") and code.co_varnames[0] in local_ns:
            return local_ns[code.co_varnames[0]]
        owner = getattr(code, "co_qualname", code.co_name).rpartition(".")[0]
        if owner and "<" not in owner:
            try:
                return _resolve(_parse(owner), {}, f.f_globals)
            except Exception:
                pass
        if "self" in local_ns:  # closure inside a method
            return local_ns["self"]
    module = _module_of(f.f_globals)
    return module if module is not None else f.f_globals.get("__name__")


def arguments(f):
    code = f.f_code
    count = code.co_argcount + code.co_kwonlyargcount
    count += 1 if code.co_flags & 0x04 else 0  # *args
    count += 1 if code.co_flags & 0x08 else 0  # **kwargs
    local_ns = f.f_locals
    return [[name, describe(local_ns[name])] for name in code.co_varnames[:count] if name in local_ns]


def _caller(f):
    f = f.f_back
    while f is not None and (f.f_code.co_filename.startswith("<") or "/debugpy/" in f.f_code.co_filename):
        f = f.f_back
    return f


def _live_frames(f):
    live = set()
    while f is not None:
        live.add(f)
        f = f.f_back
    return live


# ---------------------------------------------------------------------------- native calls

def _traced(filename):
    if filename.startswith("<") or "/debugpy/" in filename or filename.endswith("runpy.py"):
        return False
    if _SCOPE == "everything":
        return True
    if filename.startswith(_ROOT) and "site-packages" not in filename:
        return True
    if _SCOPE == "project":
        return False
    return "site-packages" in filename or "dist-packages" in filename


def _hidden(function):
    code = getattr(function, "__code__", None)
    if code is None:
        return False
    hidden = _hidden_codes.get(code)
    if hidden is None:
        hidden = _hidden_codes[code] = _DONT_TRACE.get(code.co_filename.replace("\\", "/").rsplit("/", 1)[-1]) == 1
    return hidden


def _python_init(cls):
    """The Python __init__ (or __new__) run when instantiating cls, None if it is native."""
    found = _pyinit.get(cls, 0)
    if found == 0:
        found = None
        for klass in getattr(cls, "__mro__", ()):
            d = getattr(klass, "__dict__", {})
            init, new = d.get("__init__"), d.get("__new__")
            if isinstance(new, staticmethod):
                new = new.__func__
            if isinstance(init, types.FunctionType) or isinstance(new, types.FunctionType):
                found = init if isinstance(init, types.FunctionType) else new
                break
        try:
            _pyinit[cls] = found
        except TypeError:
            pass
    return found


def _python_name(callee):
    """Name of the frame the debugger will show for a call to the Python callable callee"""
    if isinstance(callee, type):
        init = _python_init(callee)
        return init.__name__ if init is not None else None
    return getattr(getattr(callee, "__func__", callee), "__name__", None)


def _on_call(code, offset, callee, arg0):
    traced = _codes.get(code)
    if traced is None:
        traced = _codes[code] = _traced(code.co_filename)
    if not traced:
        return _MON.DISABLE
    if _thread.get_ident() != _THREAD:
        return None
    hidden = False
    python = False
    if isinstance(callee, _PYFN):
        hidden = _hidden(getattr(callee, "__func__", callee))
        python = not hidden
    elif isinstance(callee, type):
        init = _python_init(callee)
        if init is not None:
            hidden = _hidden(init)
            python = not hidden
    elif isinstance(getattr(type(callee), "__call__", None), types.FunctionType):
        return None
    depth = _depth(sys._getframe(1))
    if python:
        # the debugger will stop in the callee: only its call site (column) is noted
        _buf.append(("python", code, offset, _python_name(callee), None, depth, False))
    else:
        _buf.append(("native", code, offset, callee, arg0, depth, hidden))
    return None


def _capture(f):
    watch = _watches.pop(f, None)
    if watch is not None:
        watch_id, expressions = watch
        local_ns, global_ns = f.f_locals, f.f_globals
        _late[watch_id] = {e: read(e, local_ns, global_ns) for e in expressions}


def _on_return(code, offset, value):
    f = sys._getframe(1)
    frame_id = _tracked.pop(f, None)
    if frame_id is not None:
        _returned[frame_id] = describe(value)
    _generators.pop(f, None)
    _capture(f)


def _on_unwind(code, offset, exception):
    # an exception leaves the frame after its last statement (finally): the collector knows
    # whether that statement completed, the values are read anyway
    f = sys._getframe(1)
    _tracked.pop(f, None)
    _generators.pop(f, None)
    _capture(f)


def _on_yield(code, offset, value):
    f = sys._getframe(1)
    frame_id = _generators.get(f)
    if frame_id is not None and _thread.get_ident() == _THREAD:
        _buf.append(("yield", code, offset, value, frame_id, _depth(f), False))


def _enable(code, event):
    _MON.set_local_events(_TOOL, code, _MON.get_local_events(_TOOL, code) | event)


def _enable_return(code):
    _enable(code, _MON.events.PY_RETURN)


def _line(code, offset):
    """1-based line and column of the instruction at offset"""
    positions = _positions.get(code)
    if positions is None:
        positions = _positions[code] = list(code.co_positions())
    i = offset // 2
    position = positions[i] if i < len(positions) else (None, None, None, None)
    line = position[0] if position[0] is not None else code.co_firstlineno
    return line, (position[2] + 1 if position[2] is not None else None)


def _drain_calls():
    records = []
    for kind, code, offset, a, b, depth, hidden in _buf:
        line, column = _line(code, offset)
        record = {"kind": kind, "file": code.co_filename, "line": line, "column": column, "depth": depth}
        if kind == "python":
            record["name"] = a
        elif kind == "yield":
            record["value"] = describe(a)
            record["frame"] = b
        else:
            callee, arg0 = a, b
            recv = None
            if isinstance(callee, _DESC):
                recv, arg0 = arg0, _MISSING
            elif isinstance(callee, types.FunctionType):
                c = callee.__code__
                if c.co_argcount > 0 and c.co_varnames[0] == "self" and arg0 is not _MON.MISSING:
                    recv, arg0 = arg0, _MISSING
            elif not isinstance(callee, type):
                recv = getattr(callee, "__self__", None)  # bound method, or the module of a builtin function
            record.update({"name": getattr(callee, "__qualname__", None) or type(callee).__name__,
                           "hidden": hidden,
                           "recv": None if recv is None else describe(recv),
                           "arg0": None if arg0 is _MISSING or arg0 is _MON.MISSING else describe(arg0)})
        records.append(record)
    _buf.clear()
    return records


# ---------------------------------------------------------------------------- entry points

def install(root, scope):
    """Called once, from the frame where the collection starts."""
    global _ROOT, _SCOPE, _BASE_DEPTH, _MON, _TOOL, _THREAD
    _ROOT, _SCOPE = root, scope
    _THREAD = _thread.get_ident()
    # calibrate the depths on this frame (the adapter is suspended on a line, not on a return)
    _BASE_DEPTH = _depth(sys._getframe())
    _MON = getattr(sys, "monitoring", None)
    if _MON is not None:
        for tool in (4, 3, 1, 2):
            if _MON.get_tool(tool) is None:
                _TOOL = tool
                break
    if _TOOL is not None:
        _MON.use_tool_id(_TOOL, "d3-agent")
        _MON.register_callback(_TOOL, _MON.events.CALL, _on_call)
        _MON.register_callback(_TOOL, _MON.events.PY_RETURN, _on_return)
        _MON.register_callback(_TOOL, _MON.events.PY_UNWIND, _on_unwind)
        _MON.register_callback(_TOOL, _MON.events.PY_YIELD, _on_yield)
        # PY_RETURN is enabled per watched code object; PY_UNWIND can only be global
        _MON.set_events(_TOOL, _MON.events.CALL | _MON.events.PY_UNWIND)
    module = types.ModuleType("_d3_agent")
    module.step = step
    module.read = read
    module.read_all = read_all
    module.describe = describe
    sys.modules["_d3_agent"] = module
    return _Raw(json.dumps({"native_calls": _TOOL is not None, "depth": _BASE_DEPTH}))


def read_all(local_ns, global_ns, expressions_text):
    """Read the expressions of the JSON array expressions_text: {expression: value}"""
    return _Raw(json.dumps({e: read(e, local_ns, global_ns) for e in json.loads(expressions_text)}))


def step(local_ns, global_ns, request_text):
    """Called at each stop, in the namespaces of the frame where the debuggee is suspended.
    request: {"frame": {"name", "line"}, "reads": [expr], "call": bool, "caller": bool,
              "returns": bool, "watch": {"id", "expressions"} or null}"""
    request = json.loads(request_text)
    answer = {"depth": _BASE_DEPTH,
              "calls": _drain_calls() if _TOOL is not None else [],
              "late": dict(_late),
              "returned": dict(_returned),
              "tracks_returns": _TOOL is not None}
    _late.clear()
    _returned.clear()
    answer["reads"] = {e: read(e, local_ns, global_ns) for e in request.get("reads", ())}
    if request.get("returns"):
        values = local_ns.get("__pydevd_ret_val_dict") or {}
        answer["returns"] = {str(k): describe(v) for k, v in dict(values).items()}
    spec = request.get("frame") or {}
    f = _find_frame(spec.get("name"), spec.get("line"), global_ns) if spec else None
    if f is not None:
        if request.get("call"):
            answer["receiver"] = describe(receiver(f))
            answer["args"] = arguments(f)
            if _TOOL is not None and spec.get("id") is not None:
                # a generator seen before is resumed (after a yield to a Python consumer)
                previous = _generators.get(f)
                if previous is not None:
                    answer["resumed_from"] = previous
                # its return value is read by the agent when it returns
                _tracked[f] = str(spec["id"])
                _enable_return(f.f_code)
                if f.f_code.co_flags & _GENERATOR_FLAGS:
                    _generators[f] = str(spec["id"])
                    _enable(f.f_code, _MON.events.PY_YIELD)
        if request.get("caller"):
            caller = _caller(f)
            answer["caller_receiver"] = None if caller is None else describe(receiver(caller))
        live = _live_frames(f)
        for stale in [w for w in _watches if w not in live]:
            del _watches[stale]
        # a suspended generator is not on the stack, but still alive
        for stale in [t for t in _tracked if t not in live and t not in _generators]:
            del _tracked[stale]
        watch = request.get("watch")
        if watch and watch.get("expressions") and _TOOL is not None:
            _watches[f] = (str(watch["id"]), list(watch["expressions"]))
            _enable_return(f.f_code)
        else:
            _watches.pop(f, None)
    answer["found_frame"] = f is not None
    return _Raw(json.dumps(answer))
