---
name: go-hexagonal-ddd
description: Hexagonal / DDD layout for Go services organised in bounded contexts (internal/<context>/{domain,app,inbound,outbound}), with per-port packages, sibling `<port>test` mock packages, an `app` that implements use-case ports, a composition root per context, anti-corruption bridges between contexts, public HTTP contracts in pkg/<context>/http/v1 and go-arch-lint boundaries. Uses the scaffor template in template/go-hexagonal-ddd for deterministic scaffolding and go-surgeon CLI for every Go file read/edit. Use when creating a new Go project or bounded context, adding an aggregate, a repository/outbound port, a use case, an HTTP handler, a Postgres adapter, a mock, or a cross-context dependency, or when checking that Go code respects these boundaries.
author: JLugagne
---

# go-hexagonal-ddd: bounded-context hexagonal architecture for Go

This skill is deterministic: **scaffor** creates the file structure and wiring from `template/go-hexagonal-ddd`, then **go-surgeon** reads and edits Go code through the AST. Use the CLIs instead of hand-writing boilerplate or using text editors on `.go` files.

The template folder replaces the old copy-paste examples: every file kind lives in `template/go-hexagonal-ddd/**/*.tmpl` (including `go-arch-lint.yml.tmpl`), and its workflow hints live in `template/go-hexagonal-ddd/manifest.yaml`. The remaining reference is the test strategy in `references/testing.md`.

## 0. Tooling: scaffor and go-surgeon

### 0.1 scaffor template location and arguments

The template source is `<skill-dir>/template`; it contains one template directory `go-hexagonal-ddd/` with `manifest.yaml` and the `.tmpl` files. `<skill-dir>` is the directory containing this `SKILL.md` (for example `~/.claude/skills/go-hexagonal-ddd`).

```bash
# Point at the skill's template source explicitly
SKILL_DIR=/path/to/skills/go-hexagonal-ddd
scaffor --templates-dir "$SKILL_DIR/template" list
scaffor --templates-dir "$SKILL_DIR/template" doc go-hexagonal-ddd --all
scaffor --templates-dir "$SKILL_DIR/template" doc go-hexagonal-ddd add_aggregate

# Validate the template itself
scaffor --templates-dir "$SKILL_DIR/template" lint go-hexagonal-ddd
scaffor --templates-dir "$SKILL_DIR/template" test go-hexagonal-ddd

# Execute against a repository (default is the current working directory)
scaffor --templates-dir "$SKILL_DIR/template" execute go-hexagonal-ddd add_aggregate \
  --set Context=orders --set ModulePath=github.com/acme/app \
  --set Entity=Order --set MigrationNumber=00001 \
  --dir /path/to/repo
```

**Arguments that select the template path and output path:**

| Argument | Where | Meaning |
|---|---|---|
| `--templates-dir <path>` | global scaffor flag, **before** the subcommand | Directory scanned for template folders (`<path>/go-hexagonal-ddd/manifest.yaml`). Overrides `template_sources` from `~/.config/scaffor/config.yml`. Here it must point to `<skill-dir>/template`. Without it scaffor uses its global config, or falls back to `<repo>/.scaffor-templates/`. To avoid the flag, copy/symlink `template/go-hexagonal-ddd` into `<repo>/.scaffor-templates/go-hexagonal-ddd` or declare `<skill-dir>/template` in `~/.config/scaffor/config.yml`. |
| `--dir <path>` | `scaffor execute` flag, **after** `<template> <command>` | Output root: every relative `destination` is written under this directory and `shell_commands` run with it as working directory. Defaults to the current working directory; absolute destinations are left as-is. |
| `--set Key=Value` | `scaffor execute` | Supplies template variables. Repeat once per variable. |
| `--skip` | `scaffor execute` | Silently skip destinations that already exist instead of failing. |
| `--force` | `scaffor execute` | Overwrite existing destinations instead of failing. |
| `--dry-run` | `scaffor execute` | Render files/injections but print `shell_commands` instead of running them. |

The bundled template exposes these commands (`scaffor doc go-hexagonal-ddd <command>` is authoritative for variables and hints):

| Command | Variables | What it scaffolds |
|---|---|---|
| `bootstrap` | `AppName`, `ModulePath`, `Context` | Compiling project skeleton (`go.mod`, `main.go`, `cmd/<app>`, `Makefile`, `.go-arch-lint.yml`, `internal/pkg/{httpjson,postgres}`, config example) + first context via `post_commands: add_context`. |
| `add_context` | `ModulePath`, `Context` | Context skeleton: `init.go` composition root, domain kernel (errors, IDs, Actor, Event), outbound ports under `domain/repositories/` (`uow`, `eventpub`), app (`Deps`/`App`/`New`), pgadapter base + migrations embed, HTTP router/shared/commands/queries/converters, `pkg/<c>/http/v1`, and `.go-arch-lint.yml` context entries. |
| `add_aggregate` | `Context`, `ModulePath`, `Entity`, `MigrationNumber` (default `00001`) | Full vertical slice: entity, repo port + mock, uc ports + mocks, app implementation, pgadapter + migration, HTTP handlers/converters, v1 DTOs, e2e stub, plus all injections (app Deps/ports, init.go Module method + repo wiring, uow accessor + mock + tx adapter, command/query App interfaces + routes). |
| `add_outbound_port` | `Context`, `ModulePath`, `Port`, `Adapter` | Domain port interface + `<port>test` mock + adapter package whose constructor returns the port interface. |
| `add_bridge` | `Context`, `ModulePath`, `Other`, `Port` | Consumer-side domain `<other>port` interface + `bridge/<other>adapter` anti-corruption adapter. |

Rules for scaffor:
- Run `scaffor doc go-hexagonal-ddd <command>` before executing; read the printed hint after executing and follow its next steps.
- Never hand-write a file or wiring that an existing template command already covers.
- Template commands generate mocks with `go-surgeon mock` and wire existing files with `scaffor` injections, so both tools stay consistent.
- Verify the template itself with `scaffor lint go-hexagonal-ddd` and `scaffor test go-hexagonal-ddd` after editing `template/`.

### 0.2 go-surgeon CLI for every Go read and edit

After scaffolding, use **go-surgeon** exclusively for `.go` files — reading, exploring, creating, editing, mocking, test stubs and renames. It preserves comments/formatting and manages imports. Discover operations with `go-surgeon discovery` or `go-surgeon skill`.

| Task | go-surgeon command |
|---|---|
| Orient in a repo | `go-surgeon graph --summary --deps` |
| List a package's symbols | `go-surgeon graph --symbols --dir internal/<c>/domain` |
| Read a declaration / function body | `go-surgeon symbol <Name> --body` or `go-surgeon symbol <Receiver.Method> --body --dir <dir>` |
| Read a file or range | `go-surgeon read <file> [--from N --to M]` |
| Find declaration / references | `go-surgeon find-definition <Name>`; `go-surgeon find-references <Name>` |
| Create a new Go file | `go-surgeon create-file --file <path>` (source on stdin; runs goimports) |
| Add a struct/type declaration | `go-surgeon add-struct --file <file>` (type declaration on stdin, no `package`/`imports`) |
| Replace a struct/type declaration | `go-surgeon update-struct --file <file> --id <Struct>` |
| Add a function or method | `go-surgeon add-func --file <file>` (full `func ...` on stdin) |
| Replace a function or method | `go-surgeon update-func --file <file> --id <Func\|Receiver.Method>` |
| Delete a function / method | `go-surgeon delete-func --file <file> --id <Func\|Receiver.Method>` |
| Add interface **and** mock atomically | `go-surgeon add-interface --file <iface.go> --mock-file <mock.go> --mock-name Mock<X>` |
| Update interface and regenerate mock | `go-surgeon update-interface --file <iface.go> --id <Iface> --mock-file <mock.go> --mock-name Mock<X>` |
| Regenerate a mock after interface change | `go-surgeon mock <module>/internal/<c>/domain/repositories/<port>.<Iface> --mock-name Mock<Iface> --file <mock.go>` (or `.../usecases/<x>uc.<Iface>` for inbound ports) |
| Implement missing interface methods on a struct | `go-surgeon implement <pkg.Iface> --receiver '*Type' --file <file>` |
| Insert a call/statement in a function | `go-surgeon insert-call --file <file> --id <Func\|Receiver.Method> --call '<stmt>' --position after:<marker>\|end-of-body\|before-return` |
| Generate a table-driven test skeleton | `go-surgeon test -f <file.go> -i <Func\|Receiver.Method>` |
| Rename safely across the module | `go-surgeon rename-symbol OLD NEW [--receiver <Type>] [--preview]` |
| Batch coordinated AST edits (up to 15) | `go-surgeon execute <plan.yaml>` |
| Preview any edit | append `--dry-run` |

Universal go-surgeon rules:
- Read a symbol with `symbol --body` before `update-func` / `delete-func` / `update-struct`.
- `add-struct` / `add-func` / `update-func` / `update-struct` take **raw Go declarations** on stdin — no `package` or `import (...)`; goimports runs after every edit.
- Tests: generate the stub with `go-surgeon test`, then fill the cases. When fixing a bug: write the failing test first, see it fail, then fix with `go-surgeon update-func`.
- Validate with `go build ./...`, `go test -race -count=1 ./...`, `go vet ./...`, `golangci-lint run`, `go-arch-lint check` (or `make test-short`, `make test`, `make lint`).

## 1. Repository layout

```
main.go                         # calls cmd/<app>.Execute(); nothing else
cmd/<app>/                      # cobra commands (serve, worker, migrate): load config, build backends, call <context>.New(...)
cmd/<tool>/                     # extra binaries, same rules as cmd/<app>
configs/                        # sample YAML config
internal/
  pkg/                          # shared technical kernel, NO business code, depends on nothing internal
    backends/ config/ httpjson/ httpserver/ logger/ postgres/ buildinfo/ ...
  <context>/                    # one directory per bounded context
    init.go                     # composition root: Deps, Module, Migrate(), New()
    config/                     # (optional) koanf subtree of this context -> domain values
    domain/                     # the core: entities, value objects, errors, ports
      *.go                      #   entities, VOs, typed IDs, errors.go, events, pure services
      domain_test.go            #   package domain_test
      repositories/             #   ALL outbound ports live here
        <x>repo/                #     persistence port for aggregate <x>
          <x>repotest/mock.go   #       function-field mock
          <x>repotest/contract.go #     shared TestContract(t, repo) suite
        uow/ + uowtest/         #     unit-of-work port (transaction over several repos)
        eventpub/ + eventpubtest/ #   event publisher port (the template ships eventpub;
                                  #   other publishers follow the same <name>pub/ + <name>pubtest/ pattern)
        policy/ + policytest/   #     authorization/visibility port
        <otherport>/ + <otherport>test/         # any other outbound port (external API, file storage, queue...)
        <othercontext>port/ + ...porttest/      # port toward ANOTHER context (implemented by bridge/)
      usecases/<x>uc/           #   inbound ports: <X>Commands + <X>Queries interfaces
        <x>uctest/mock.go       #   function-field mocks of those inbound ports
      catalog/                  #   (optional) static seed data
    app/                        # use-case implementation: ONE App struct implementing every *uc port
      app.go                    #   Deps, App, New(), shared helpers (requireActor, publish...)
      ports.go                  #   var _ xuc.XCommands = (*App)(nil) ... compile-time checks
      <aggregate>.go            #   one file per aggregate / use-case family
      *_test.go                 #   package app_test, uses the *test mocks
      *_internal_test.go        #   package app, for unexported helpers only
    inbound/                    # driving adapters
      http/
        router.go               #   App interface = union of the sub-package App interfaces; SetupRouter()
        commands/               #   write handlers (POST/PUT/PATCH/DELETE)
        queries/                #   read handlers (GET)
        converters/             #   domain <-> pkg/<context>/http/v1 mapping
        shared/                 #   ActorFromRequest, WithActor, WriteDomainError, PathID, query parsing
        stream/                 #   (optional) SSE
      <transport>/              #   other drivers: mail receiver, poller, cli...
    outbound/                   # driven adapters, one package per technology
      pgadapter/                #   all repositories + UoW + event bus on pgx; migrations/ embedded (goose)
      <tech>/                   #   one package per technology or vendor
        <tech>test/             #   (optional) fixtures/fakes for that adapter's tests
    bridge/<other>adapter/      # anti-corruption layer: implements domain/repositories/<other>port with the other context's *uc ports
    <tech>jobs/                 #   (optional) job transport implementing a queue port + workers
pkg/
  <context>/http/v1/            # PUBLIC API contract: JSON DTOs only (request/response structs), no logic, no imports of internal/
tests/
  e2e-api/                      # black-box API tests over real Postgres (testcontainers), package e2eapi_test
.go-arch-lint.yml               # boundaries (see §4; generated/adjusted by scaffor)
.golangci.yml                   # standard + bodyclose errorlint gosec misspell noctx revive unconvert unparam; gofmt+goimports
Makefile                        # build, test (-race -count=1), test-short, lint (vet + golangci + arch-lint), arch-lint
```

**Ports vs repositories:** a *port* is any interface owned by the domain (`domain/`). **Inbound** ports live under `domain/usecases/<x>uc`; **all outbound ports** live under `domain/repositories/` — persistence repositories (`<x>repo`), `uow`, publisher ports (`<name>pub`, e.g. `eventpub`), `policy`, external adapters and `<other>port` toward another context. A *repository* is the outbound persistence port of an aggregate, and sits next to the other outbound ports under `domain/repositories/`; adapters live in `outbound/<tech>` and implement those ports.

Package naming: port packages are `<noun>repo`, `<noun>uc`, `<noun>pub`, `<noun>port`; their mocks are always the same name + `test` in a **sub-directory** (`orderrepo/orderrepotest`). Never put mocks next to the interface or in `app`. Every persistence repository's `<x>repotest` package also ships `contract.go` with `TestContract(t *testing.T, repo <x>repo.<X>Repository)`, which every adapter test runs against the real adapter.

Mapping concepts to tools:

| Concept | Scaffor command | go-surgeon commands |
|---|---|---|
| Project skeleton | `execute go-hexagonal-ddd bootstrap --set AppName=... --set ModulePath=... --set Context=...` | `create-file`, `add-struct`, `add-func` only for files not covered by the template |
| Bounded context skeleton | `execute go-hexagonal-ddd add_context --set Context=... --set ModulePath=...` | `add-func` / `update-func` for context-specific config/helpers |
| Aggregate across layers | `execute go-hexagonal-ddd add_aggregate --set Context=... --set ModulePath=... --set Entity=... --set MigrationNumber=...` | `symbol --body`, `update-struct`, `update-func`, `insert-call` for business logic |
| Domain entity / value object | included in `add_aggregate` | `update-struct --file internal/<c>/domain/<x>.go --id <X>`, `add-func --file ...`, `test -f ... -i New<X>` |
| Repository / outbound port + mock + contract | included in `add_aggregate` (or `add_outbound_port` for external deps) | `update-interface --file <port.go> --id <Iface> --mock-file <mock.go> --mock-name Mock<Iface>`, then `mock ...`; adapter tests call `<x>repotest.TestContract(t, repo)` |
| Use-case port (Commands/Queries) | included in `add_aggregate` | `update-interface --file .../usecases/<x>uc/<x>uc.go --id <X>Commands --mock-file ... --mock-name Mock<X>Commands` (same for Queries) |
| App implementation | included in `add_aggregate` | `update-struct` on `Deps`/`App`, `update-func` on `New` and methods, `test -f internal/<c>/app/<x>.go -i App.<Method>` |
| Postgres adapter + migration | included in `add_aggregate` | `update-func` on adapter methods; regenerate/read with `symbol` |
| HTTP handlers / converters / DTOs | included in `add_aggregate` | `update-func` for handler bodies, `insert-call` for extra routes, `test -f ... -i <handler>` |
| Unit of work accessor | injected by `add_aggregate` | `update-interface --file internal/<c>/domain/repositories/uow/uow.go --id Repositories`, `add-func` on mock and pgadapter |
| External outbound port | `execute go-hexagonal-ddd add_outbound_port --set Port=... --set Adapter=...` | `update-struct` / `update-func` to inject in `app.Deps`/`App`/`New`; `mock <module>/... --mock-name Mock<Port> --file ...` |
| Cross-context bridge | `execute go-hexagonal-ddd add_bridge --set Other=... --set Port=...` | `update-interface` on `<other>port`, `add-func`/`update-func` in `bridge/<other>adapter` |

## 2. Layers and what each one may contain

| Layer | Contains | Must NOT contain |
|---|---|---|
| `domain` (root pkg) | Entities with **unexported fields** + getters, `New<Entity>(...) (*E, error)` validating constructor, `Reconstitute<Entity>(...)` trusted rebuild from storage (no validation), behaviour methods taking `now time.Time`, `<Entity>Attributes` struct for editable fields, typed IDs (`type OrderID string`, `Parse<X>ID`, `NewID()` = UUIDv7), enum types with `Parse<Enum>`, `Actor` (user/system), events, errors | SQL, JSON tags, HTTP, `time.Now()` calls, logging, any import of another layer or context |
| `domain/repositories/<port>` | **Every outbound port** (persistence `<x>repo`, `uow`, publishers `<name>pub` e.g. `eventpub`, `policy`, external APIs, `<other>port`). One Go interface per concern + its parameter/result structs. Doc comment states which domain errors each method returns | Implementations, adapters |
| `domain/repositories/<port>/<port>test` | `Mock<Iface>` with one `<Method>Fn` field per method; unset func **panics** `"Mock<Iface>.<Method>Fn not set"`; `var _ port.Iface = (*MockIface)(nil)`; persistence repos also ship `contract.go` with `TestContract(t, repo)` | Logic, state, assertions, real I/O |
| `domain/usecases/<x>uc` | `<X>Commands` (mutations) and `<X>Queries` (never mutate) interfaces, first args always `(ctx, actor *domain.Actor, ...)`; read models only when the use case needs them | Implementation |
| `app` | `Deps` struct (exported fields, all ports + `Now func() time.Time`), `App` struct (unexported copies), `New(Deps) *App` defaulting `Now` to `time.Now`; orchestration: authz check, load via repo, call entity behaviour, persist, publish events **after** commit, log publish failures without failing | SQL, HTTP, concrete adapters, business rules that belong on the entity |
| `inbound/http` | gorilla/mux handlers on a `svc{app App}` value; each sub-package declares the narrow `App` interface it needs (embedding `*uc` ports). Handler = decode v1 request → converters → app call → converters → `httpjson.Respond`. All errors via `shared.WriteDomainError` | Business logic, repositories |
| `outbound/<tech>` | Constructors return the **port interface** (`func NewOrderRepository(db DBTX) orderrepo.OrderRepository`), private struct, private DTOs/scan funcs, map DB errors (unique violation `23505` → domain conflict error, `pgx.ErrNoRows` → `Err<X>NotFound`), wrap others (`errors.Join(errors.New("pgadapter: "+op), err)`) | Imports of `app`, `inbound`, other contexts |
| `bridge/<other>adapter` | Implements `domain/repositories/<other>port.<Iface>` by calling the other context's `*uc` ports, translating types, IDs, actors and errors both ways | Imports of the other context's app/adapters |
| `init.go` (composition root) | `Deps` (shared resources: ctx, router, pool, guards, logger), `Module` (what other contexts may use, exposed as **port interfaces** via methods), `Migrate()`, `New(Deps) (*Module, error)` building adapters → `app.New` → `SetupRouter` | Business logic |
| `pkg/<ctx>/http/v1` | JSON structs with snake_case tags; timestamps as RFC3339 strings; optional values as pointers | Anything from `internal/` |

### Errors
`domain/errors.go` defines a `*Error{Code, Message, parent}` with `NewError` for **category sentinels** (`ErrNotFound`, `ErrValidation`, `ErrConflict`, `ErrForbidden`, `ErrUnauthorized`) and `Wrap(category, CODE, msg)` for concrete errors (`ErrOrderNotFound = Wrap(ErrNotFound, "ORDER_NOT_FOUND", ...)`). Inbound maps families with `errors.Is` to status codes and writes `{code, message}`; unknown errors become a logged generic 500. Each context has its own `errors.go`; never share error values across contexts (the bridge translates).

To add a concrete domain error, read `domain/errors.go` with `go-surgeon symbol NewError --body --dir internal/<c>/domain`, then edit with `go-surgeon add-func` or `update-func`; add/update its test with `go-surgeon test -f internal/<c>/domain/errors.go -i <Func>`.

### Unit of work
`domain/repositories/uow`: `Repositories` interface (one accessor per tx-bound repo) + `UnitOfWork.Do(ctx, fn func(ctx, r Repositories) error) error` (commit on nil, rollback otherwise, fn's error returned unchanged). The pg implementation builds the same repository constructors on `pgx.Tx` thanks to the `DBTX` interface (satisfied by `*pgxpool.Pool` and `pgx.Tx`). Events produced inside `Do` are collected and published after it returns.

`add_aggregate` injects the accessor into `uow.Repositories`, `uowtest.MockRepositories` and `pgadapter.txRepositories`. To adjust the interface directly: `go-surgeon update-interface --file internal/<c>/domain/repositories/uow/uow.go --id Repositories` (stdin receives the full interface); mock methods: `go-surgeon add-func --file .../uowtest/mock.go` or `update-func`.

### Persistence
- Each context owns its tables, prefixed by context name (`<c>_orders`), and its own goose migrations in `outbound/pgadapter/migrations/NNNNN_name.sql`, embedded with `//go:embed migrations/*.sql` and exposed by `Migrations() fs.FS`; `internal/pkg/postgres.Migrate(ctx, pool, fs, "<context>", log)` runs them with a per-context version table. `Migrate` must be idempotent; `New` calls it.
- Every persistence adapter test runs the shared contract suite from `<x>repotest`: `TestContract(t, repo)` (in `domain/repositories/<x>repo/<x>repotest/contract.go`) so all adapters satisfy the same port behaviour.
- Optimistic locking with a `version` column for concurrently edited aggregates (`ErrVersionConflict`).

## 3. Boundaries (go-arch-lint, `.go-arch-lint.yml`)

`bootstrap` and `add_context` generate/update `.go-arch-lint.yml` automatically with one component block per context. Test files are excluded from the check. Allowed dependencies per component (per context `<c>`):

| Component (`in`) | mayDependOn |
|---|---|
| `<c>_domain` (`internal/<c>/domain/**`) | `<c>_domain` only |
| `<c>_app` (`internal/<c>/app/**`) | `<c>_domain`, `shared_pkg` |
| `<c>_inbound` (`internal/<c>/inbound/**`) | `<c>_domain`, `<c>_inbound`, `shared_pkg`, `public_pkg` |
| `<c>_outbound` (`internal/<c>/outbound/**`) | `<c>_domain`, `<c>_outbound` |
| `<c>_config` | `<c>_domain` (or itself) |
| `<c>_bridge` (`internal/<c>/bridge/**`) | `<c>_domain`, `<other>_domain` |
| `<c>_jobs` | `<c>_domain` |
| `<c>_composition` (`internal/<c>`, exact) | every `<c>_*`, `<other>_domain` if bridged, `shared_pkg`, `public_pkg` |
| `shared_pkg` (`internal/pkg/**`) | `shared_pkg` |
| `public_pkg` (`pkg/**`) | nothing |
| `cmd` | all `*_composition`, `shared_pkg`, web assets |
| `entrypoint` (`.`) | `cmd` |

Consequences to respect even where the linter is lax:
- `app` never imports `outbound`/`inbound`; `outbound` never imports `app`; adapters never import each other across contexts.
- Cross-context calls go: context A's `app` → A's `domain/<b>port` interface → A's `bridge/<b>adapter` → B's `domain/usecases/*uc` interfaces (from B's `Module`). Never reach B's app, repos or tables.
- `shared_pkg` (`internal/pkg`) is pure technical plumbing (HTTP server, JSON helpers, logger in ctx, config loading, Postgres pool/migrate). If it needs a domain type, it is in the wrong place.
- `pkg/<c>/http/v1` is the only thing an external client (frontend, CLI tools, other services) may import.

`template/go-hexagonal-ddd/go-arch-lint.yml.tmpl` is the arch-lint source; scaffor maintains `.go-arch-lint.yml` through `bootstrap`/`add_context`. `make lint` runs `go vet`, `golangci-lint run` and `go-arch-lint check`.

## 4. Workflows

### New project
```bash
scaffor --templates-dir "$SKILL_DIR/template" execute go-hexagonal-ddd bootstrap \
  --set AppName=app --set ModulePath=github.com/acme/app --set Context=orders \
  --dir /path/to/repo
```
Then add aggregates with `add_aggregate` (below). The template creates a compiling skeleton and runs `go mod tidy`; edit Go files with go-surgeon only.

### New bounded context `<c>` in an existing project
1. `scaffor --templates-dir "$SKILL_DIR/template" execute go-hexagonal-ddd add_context --set Context=<c> --set ModulePath=<module> --dir <repo>`.
2. `scaffor` creates the domain kernel, `app`, `pgadapter`, HTTP router/shared, `pkg/<c>/http/v1`, `init.go`, and injects the `<c>_*` blocks into `.go-arch-lint.yml`.
3. Wire `<c>.New(...)` in `cmd/<app>/serve.go` (and `worker.go`/`migrate.go`) using `go-surgeon update-func` / `insert-call`.
4. Add an aggregate with `add_aggregate`; add the e2e test harness entry in `tests/e2e-api/<c>_test.go`.

### New aggregate / use case `<x>` in an existing context
1. Run one command:
   ```bash
   scaffor --templates-dir "$SKILL_DIR/template" execute go-hexagonal-ddd add_aggregate \
     --set Context=<c> --set ModulePath=<module> --set Entity=<X> \
     --set MigrationNumber=<NNNNN> --dir <repo>
   ```
   It creates the domain entity, repository port + go-surgeon mock + `TestContract` suite, use-case ports + go-surgeon mocks, app methods, pgadapter + goose migration, HTTP commands/queries/converters, public v1 DTOs and e2e stub, and injects:
   - `app/app.go` (`Deps`, `App`, `New`), `app/ports.go` (`var _` assertions)
   - `init.go` (`Module.<X>Queries`, repository construction)
   - `uow` interface + mock + pgadapter tx accessor
   - `inbound/http/commands` and `queries` `App` interfaces + route registration
2. Read the printed hint and adjust business logic with go-surgeon:
   - `go-surgeon symbol <X> --body --dir internal/<c>/domain`
   - `go-surgeon update-struct --file internal/<c>/domain/<x>.go --id <X>` and `go-surgeon add-func --file ...`
   - `go-surgeon update-func --file internal/<c>/app/<x>.go --id App.Create<X>` (and other methods)
   - `go-surgeon update-func --file internal/<c>/outbound/pgadapter/<x>.go --id <x>Repository.Create` for SQL changes
3. Write tests:
   - adapter contract: call `<x>repotest.TestContract(t, repo)` from each adapter test (e.g. `outbound/pgadapter/<x>_test.go`, using testcontainers or a temp database)
   - `go-surgeon test -f internal/<c>/app/<x>.go -i App.Create<X>`
   - `go-surgeon test -f internal/<c>/inbound/http/converters/<x>.go -i ToPublic<X>`
   - bug fix: write the failing test first, then fix with `go-surgeon update-func`.
4. Run `make test-short`, `make test`, `make lint`.

### New outbound dependency (external API, object storage, mail...)
1. `scaffor --templates-dir "$SKILL_DIR/template" execute go-hexagonal-ddd add_outbound_port --set Context=<c> --set ModulePath=<module> --set Port=<Name> --set Adapter=<tech> --dir <repo>`.
2. Declare port methods with `go-surgeon update-interface --file internal/<c>/domain/repositories/<port>/<port>.go --id <Port> --mock-file .../<port>test/mock.go --mock-name Mock<Port>` (or `go-surgeon mock <module>/internal/<c>/domain/repositories/<port>.<Port> --mock-name Mock<Port> --file ...` after editing).
3. Implement the adapter with `go-surgeon add-func` / `update-func`; inject it into `app.Deps`/`App`/`New` via `go-surgeon update-struct` / `update-func`; wire construction in `init.go` and let `<c>.Deps` accept an override for tests.

### Dependency on another context
1. `scaffor --templates-dir "$SKILL_DIR/template" execute go-hexagonal-ddd add_bridge --set Context=<c> --set ModulePath=<module> --set Other=<other> --set Port=<Name> --dir <repo>`.
2. Define what you need on `domain/repositories/<other>port` with `go-surgeon update-interface` (your own types/errors).
3. Implement `bridge/<other>adapter` with `go-surgeon add-func` / `update-func` from the other context's `Module` getters, translating types, IDs, actors and errors both ways.
4. Wire it in `init.go` and add `<other>_domain` to `<c>_bridge`'s `mayDependOn` in `.go-arch-lint.yml`; run `go-arch-lint check`.

## 5. Checklist before finishing
- [ ] Domain imports nothing from app/inbound/outbound/other contexts/`internal/pkg`.
- [ ] Every new interface is under `domain/usecases` (inbound) or `domain/repositories` (outbound — including every repository, uow, publisher, policy, external port and cross-context port).
- [ ] Every new interface has a `<pkg>test` sibling mock with panic-on-unset funcs and a `var _` assertion (generated/updated with go-surgeon).
- [ ] Every persistence repository's `<x>repotest/contract.go` exposes `TestContract(t, repo)` and each adapter test calls it.
- [ ] `App` asserts every `*uc` interface it implements in `ports.go`.
- [ ] Constructors of adapters return the port interface.
- [ ] Time comes from `app.now`, IDs from `domain.NewID()`; entities take `now` as a parameter.
- [ ] Errors are domain `Wrap`ped errors; HTTP mapping only in `inbound/http/shared`.
- [ ] Events published after the UoW commits; publish failures logged, not returned.
- [ ] Public JSON only in `pkg/<c>/http/v1`.
- [ ] No hand-written Go boilerplate duplicating a scaffor template command; Go edits done via go-surgeon.
- [ ] `make test-short`, `make test`, `make lint`, and `go-arch-lint check` pass.
