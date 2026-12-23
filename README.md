# ash_browser_tests

<!-- package-card:overview:start -->

Real-browser tests for Phoenix and Ash applications: a Playwright case, a test generated for every declared surface, a runner for declared journeys, and assertions on the trace each test produced.

- **Status:** early. 0.x and git only. It runs ash_enterprise's browser tier in CI.
- **On the [spectrum](https://github.com/lukegalea/ash_enterprise/blob/main/docs/manifesto/08-models-observe-declarations-decide.md#the-spectrum):** underneath it: every rung uses this. It proves what a page did. It decides nothing about the domain.
- **Where it fits:** [the domain map](https://github.com/lukegalea/ash_enterprise/blob/main/docs/DOMAIN-MAP.md).

<!-- package-card:overview:end -->

## The idea in thirty seconds

A host lists its surfaces once:

```elixir
defmodule MyAppWeb.E2E.Surfaces do
  @behaviour AshBrowserTests.Surfaces.Host
  alias AshBrowserTests.{Action, Surface}

  @impl true
  def surfaces do
    [
      %Surface{id: "orders", path: "/orders", actor: :admin},
      %Surface{id: "reports", path: "/reports", actor: :manager,
        actions: [%Action{id: "export", run: &MyAppWeb.E2E.Actions.export/2}]}
    ]
  end

  @impl true
  def waivers, do: [{:surface, "legacy-export", "server-rendered, no LiveView"}]

  @impl true
  def sign_in(conn, actor, _context), do: MyAppWeb.E2E.Login.as(conn, actor)
end
```

and gets a real-browser test for each one:

```elixir
defmodule MyAppWeb.E2E.SurfacesTest do
  use AshBrowserTests.Surfaces, host: MyAppWeb.E2E.Surfaces, async: true
end
```

Each test signs in, opens the page in Chromium, waits for the LiveView to connect, and checks the trace the visit
produced, the console and the server's responses. A surface that is neither tested nor waived with a reason fails.

## Installation

```elixir
# mix.exs
{:ash_browser_tests, github: "lukegalea/ash_browser_tests", ref: "<sha>", only: :test},
# for the trace assertions, unless the host already has it:
{:ash_enterprise_telemetry, github: "lukegalea/ash_enterprise", sparse: "telemetry", ref: "<sha>"}
```

It needs Elixir 1.18, Postgres, Node and a Chromium binary. The Playwright driver comes from npm and no browser is
downloaded. The five setup steps are in [Using ash_browser_tests](guides/using-it.md#adopting-it).

## Works with

<!-- package-card:works-with:start -->

| With | You get | How it arrives | Where they join |
|---|---|---|---|
| `ash_journeys` | Declared journeys walked in a real browser, a test per journey and locale, with the run manifest and figures that approval reads. | optional dependency | [code](lib/ash_browser_tests/journeys.ex) |
| `ash_a2ui` | A generated test per table, filter preset and row action, read from the surface's own manifest. | optional dependency | [code](lib/ash_browser_tests/tables.ex) |
| `ash_enterprise_telemetry` | Assertions on the spans each test produced, from the browser's click to the database query. | development and tests | [code](lib/ash_browser_tests/backend/trace_sink.ex) |

<!-- package-card:works-with:end -->

## What it adds

<!-- package-card:surfaces:start -->

| Surface | Kind |
|---|---|
| [`AshBrowserTests.Case`](lib/ash_browser_tests/case.ex) | test case: sign-in, a key per test, failure capture |
| [`AshBrowserTests.Surfaces`](lib/ash_browser_tests/surfaces.ex) | generator: a test per declared surface and action |
| [`AshBrowserTests.Tables`](lib/ash_browser_tests/tables.ex) | generator: a test per table and preset |
| [`AshBrowserTests.Journeys`](lib/ash_browser_tests/journeys.ex) | runner for declared journeys |
| [`AshBrowserTests.Trace`](lib/ash_browser_tests/trace.ex) | assertions on spans |
| [`AshBrowserTests.Fake`](lib/ash_browser_tests/fake.ex) | stand-ins for outbound HTTP services |
| [`mix ash_browser_tests.test`, `.report`](lib/mix/tasks/ash_browser_tests.report.ex) | mix tasks: run the tier, render the report |

<!-- package-card:surfaces:end -->

## See it working

<!-- package-card:journeys:start -->

A worked example that CI runs: [`test/ash_browser_tests/surfaces_test.exs`](test/ash_browser_tests/surfaces_test.exs).

<!-- package-card:journeys:end -->

## What it does not do

<!-- package-card:limits:start -->

- For the test environment only. It is never part of a release.
- Trace assertions need the telemetry package set up in the host. Everything else works without it.
- Chromium only. No other browser is tested.
- It does not download a browser: the environment supplies Chromium.
- The host writes its own sign-in and declares its own surfaces. There is no installer.

<!-- package-card:limits:end -->

## Guides

- [Using ash_browser_tests](guides/using-it.md): setup, writing a test, the generators, journeys, tours, evidence and the report.
- [The anchor-manifest tool](tools/anchor-manifest/README.md): describes a React application's elements for journeys.

## Contributing

Change the package here, never in a host's copy. CI runs the whole suite, trace assertions included.

```bash
mix deps.get
npm ci --prefix test/playwright       # PLAYWRIGHT_SKIP_BROWSER_DOWNLOAD=1
mix test
```

It runs Chromium against a tiny Phoenix application in `test/support/fixture`. The real
Postgres repo's database is `ash_browser_tests_test`, using the standard `PG*` variables.

The anchor-manifest tool has its own suite: `cd tools/anchor-manifest && npm ci && npm test`.
Run `mix deps.get` here first: the suite compares the tool's copy of the manifest schema
with the one in `deps/ash_journeys`, at the commit `mix.lock` pins, and fails in CI when
that dependency is missing.

### Live backends

`Backend.SigNoz` and `Backend.GlitchTip` have tests against recorded responses. To run
them against a real stack:

```bash
SIGNOZ_URL=... SIGNOZ_API_KEY=... SIGNOZ_OTLP_URL=... \
GLITCHTIP_URL=... GLITCHTIP_TOKEN=... GLITCHTIP_ORG=... GLITCHTIP_DSN=... \
  mix test --only live_backends
```

## Licence

MIT. See [LICENSE](LICENSE).
