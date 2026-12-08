# web_router

A pure Redblue HTTP route matcher. It registers static, parameter, optional and
catch-all routes, matches a request method and path, captures decoded path
parameters, and distinguishes a missing path (404) from a known path with the
wrong method (405).

No capabilities, filesystem access, network access, or host-language calls are
required.

## Import

The package publishes its module from `src/web_router.rb`; the importable copy
at `modules/web_router.rb` is the entry point used by `rb test` and `rb run`.

```redblue
import web_router as R
```

## API

### `new_router(options)`

Creates an empty router. `options` may be omitted. It is a record with one
supported field:

| Field | Default | Meaning |
| --- | --- | --- |
| `case_sensitive` | `yes` | When `no`, static segments compare without regard to case. |

Boolean options accept `yes`/`no`, numeric `1`/`0`, or the text words `true`,
`false`, `1`, `0`, `on`, `off`.

```redblue
set router to R.new_router({case_sensitive: no})
```

### `add_route(router, method, pattern, handler, name)`

Adds a route and returns the updated router. `method` is text or a list of
methods; method names are trimmed and uppercased. `ANY`, `ALL` and `*` become a
wildcard method. Method tokens may use the full RFC 9110 `tchar` set (letters,
digits, and `!#$%&'*+-.^_`|~`), so custom methods such as `X+JSON` and `X.Y` are
accepted. Methods must be ASCII: non-ASCII code points are rejected before case
folding, so Unicode look-alikes such as `poſt` cannot become `POST`. `pattern`
is a slash separated path; a missing leading slash is
added. `handler` may be any value. `name` is optional metadata.

Two shorter forms are also accepted:

```redblue
R.add_route(router, "/health", "ok")             // GET route
R.add_route(router, {method: "GET", path: "/", handler: "home"})
```

The two-argument form treats the first argument as the pattern and the second as
the handler whenever the first argument looks like a path. The handler may be
any value, including text that itself looks like a path, such as
`views/home.html`, `https://example.com/x`, `""`, or `/`. A handler is required
in that form.

The returned router should normally be assigned back. A module registry keeps
the latest value for each router id, so later `match_route` calls also observe a
route that was added without assigning the result. Call `release_router` (or
its `forget_router` alias) when a router is no longer needed; the registry entry
is removed and the handle then behaves as a stable snapshot that is no longer
updated by later adds. The released id may be reused for a future router, but
the old handle keeps its original generation and is never revived by that reuse.
This keeps long-lived processes and tests from accumulating routers or retired
ids indefinitely.

```redblue
set router to R.new_router()
set router to R.add_route(router, "GET", "/users/:id", "show-user")
set router to R.add_route(router, ["GET", "HEAD"], "/health", "healthy")
R.release_router(router)
```

Pattern segments:

| Segment | Meaning |
| --- | --- |
| `users` | Static text. |
| `:id` | Named parameter that captures exactly one segment. |
| `:id?` | Optional named parameter. It must be the final segment. |
| `*path` | Catch-all that captures the remaining segments, joined by `/`. It must be the final segment. |
| `*` | Catch-all with the default parameter name `wildcard`. |

Repeated and trailing slashes are ignored. A catch-all may capture zero
segments, in which case its value is `""`. Static segments take precedence over
parameters, and parameters take precedence over a catch-all. When the match
score and static-segment count tie, routes with fewer parameters and no
catch-all win, so an exact route is never shadowed by a zero-length catch-all or
optional route; remaining ties are resolved by insertion order. An explicit
method route takes precedence over a wildcard method route, which in turn takes
precedence over a `HEAD`-to-`GET` fallback.

### `split_segments(path)`

Splits a path into its non-empty segments. Leading, trailing, and repeated
slashes are dropped; dot segments are preserved as ordinary text. The function
does not percent-decode and does not remove a query string or fragment.

```redblue
R.split_segments("/users//42/")   // ["users", "42"]
R.split_segments("/")             // []
```

### `match_route(router, method, path)`

Matches a request and returns a result record:

| Field | Meaning |
| --- | --- |
| `matched` | `yes` when a route matched the method and path. |
| `status` | `200` on a match, `405` when the path exists for another method, `404` otherwise. |
| `method_allowed` | `yes` when the request method is allowed for the path. |
| `path` | The normalized request path used for matching. |
| `method` | The normalized request method. |
| `route_method` | The method of the winning route (`GET` for a HEAD fallback). |
| `head_fallback` | `yes` when a `HEAD` request used a `GET` route. |
| `route` | The winning route record, or `nothing`. |
| `handler` | The winning handler, or `nothing`. |
| `params` | A record of decoded captured parameters. |
| `allowed_methods` | Sorted methods allowed for the path; includes `HEAD` when `GET` exists. |

Query strings and fragments are ignored. Captured parameter values are
percent-decoded; malformed escapes and byte sequences that do not form valid
UTF-8 are kept literally, and decoded NUL bytes are replaced with U+FFFD. Static
pattern segments are also percent-decoded for comparison, as is the request
target, so `/café` matches `/caf%C3%A9` and encoded pattern segments such as
`/a%3Fb`, `/a%23b`, and `/a%2Fb` can be registered and matched. An encoded slash
such as `%2F` stays within one segment, so `/a%2Fb` does not match `/a/b`. A
path without a leading slash is accepted.

```redblue
set router to R.new_router()
set router to R.add_route(router, "GET", "/users/:id", "show")
set result to R.match_route(router, "GET", "/users/42?tab=posts")
// result.matched        -> yes
// result.status         -> 200
// result.handler        -> "show"
// result.params.id      -> "42"
```

For an unknown path:

```redblue
set missing to R.match_route(router, "GET", "/nope")
// missing.matched -> no
// missing.status  -> 404
```

For a known path with an unsupported method:

```redblue
set blocked to R.match_route(router, "POST", "/users/42")
// blocked.matched         -> no
// blocked.status          -> 405
// blocked.allowed_methods -> ["GET", "HEAD"]
```

`match_route` also accepts the path-only form `match_route(router, path)`, which
assumes `GET`, and tolerates a swapped method/path pair when one argument is a
recognized HTTP method.

### `method_allowed(router, method, path)`

Returns `yes` or `no` for a method and path. Both `method_allowed(router,
method, path)` and `method_allowed(router, path, method)` are accepted. A
path-only call assumes `GET`.

```redblue
R.method_allowed(router, "GET", "/users/42")  // yes
R.method_allowed(router, "POST", "/users/42") // no
```

### `allowed_methods(router, path)`

Returns the sorted method list for a path. It is the same list reported by
`match_route`.

### `route_count(router)` and `clear_routes(router)`

`route_count` reports the number of registered routes. `clear_routes` removes
all routes and returns the updated router.

### `release_router(router)` / `forget_router(router)`

Removes the router from the module registry. The handle is returned unchanged
and continues to work as a snapshot; later `add_route` calls through it return
updated values but no longer affect other handles with the same id. The id may
later be reused for a new router, but the released handle keeps its original
generation, so it remains detached from that new router. Call this in long-lived
servers and test suites to avoid keeping every router alive for the lifetime of
the process.

```redblue
set router to R.new_router()
set router to R.add_route(router, "GET", "/health", "healthy")
R.release_router(router)
```

## Errors

Malformed input raises a catchable Redblue runtime error. This includes
non-text routers, paths, methods or patterns; NUL and other raw ASCII control
characters; invalid method characters; a missing handler in the two-argument
short form; empty or duplicate parameter names; misplaced optional or catch-all
segments; and patterns containing `#`. Percent-encoded control bytes such as
`%09` or `%7F` are still decoded normally inside captures; only raw control
characters in the method, pattern or request target are rejected. Use
`try`/`catch` when input is untrusted.

## Scope

The package matches routes only. It does not parse full URLs, serve HTTP,
perform host lookups, or invoke handlers. Use `web_url_parse` or
`web_query_string` when a request target needs full URL or query decoding.

## Attribution

Route pattern semantics are modeled on Express/path-to-regexp (MIT), Go
`net/http` ServeMux (BSD-3-Clause), the chi router (MIT), and RFC 9110 HTTP
Semantics. The implementation is original pure Redblue.

## Tests

```sh
rb test packages/web_router/tests/web_router_test.rb
rb test packages/web_router/tests/web_router_hardening_test.rb
rb test packages/web_router/tests/web_router_edge_test.rb
rb test packages/web_router/tests/web_router_stress_test.rb
rb test packages/web_router/tests/web_router_slice3_test.rb
```
