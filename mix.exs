defmodule AshBrowserTests.MixProject do
  @moduledoc """
  Reusable real-browser tests for Phoenix and Ash applications: a Playwright case
  template, a sandbox hook that needs no router change, trace assertions over
  OpenTelemetry spans, fake outbound services, and a generator that derives a test
  for every surface a host declares.

  For `:test` only. This repository is its one home: a host takes it as a git
  dependency, and changes are made here.
  """

  use Mix.Project

  @description """
  Real-browser tests for Phoenix and Ash applications: a Playwright case, a test generated
  for every declared surface, a runner for declared journeys, and assertions on the trace
  each test produced.
  """

  def project do
    [
      app: :ash_browser_tests,
      version: "0.1.0",
      elixir: "~> 1.18",
      elixirc_paths: elixirc_paths(Mix.env()),
      start_permanent: false,
      description: @description,
      source_url: "https://github.com/lukegalea/ash_browser_tests",
      # `Rows` and `Tables` live in `lib/` and call modules this package only
      # takes for its own suite: `ash` is `only: :test` here, and `ash_a2ui` is
      # optional on top of that. Compiling anywhere those are absent emits
      # "Ash.Query.for_read/2 is undefined" and friends — true, harmless, and
      # fatal under the `mix compile --warnings-as-errors` that hosts gate on.
      elixirc_options: [
        no_warn_undefined: [Ash, Ash.Query, AshA2ui.Manifest]
      ],
      deps: deps(),
      cli: cli()
    ]
  end

  def cli do
    [preferred_envs: ["ash_browser_tests.test": :test]]
  end

  def application do
    [extra_applications: [:logger, :crypto, :inets]]
  end

  defp elixirc_paths(:test), do: ["lib", "test/support"]
  defp elixirc_paths(_), do: ["lib"]

  defp deps do
    [
      # Test-only: the static checks behind test/serial_files_guard_test.exs.
      {:scoped_env, github: "lukegalea/scoped_env", tag: "v0.2.0", only: :test, runtime: false},
      # The Iron Laws judge (scripts/iron-laws.sh).
      {:ash_agent_tools, github: "lukegalea/ash_agent_tools", only: :dev, runtime: false},
      # --- The browser harness -----------------------------------------------------
      {:phoenix_test, "~> 0.14"},
      {:phoenix_test_playwright, "~> 0.19", runtime: false},
      {:playwright_ex, "~> 0.16"},
      {:phoenix, "~> 1.8"},
      {:phoenix_live_view, "~> 1.1"},
      {:phoenix_ecto, "~> 4.5"},
      {:ecto_sql, "~> 3.13"},

      # --- Fakes and backend adapters ------------------------------------------------
      {:bandit, "~> 1.5"},
      {:plug, "~> 1.16"},
      {:req, "~> 0.5"},
      {:jason, "~> 1.4"},
      {:nimble_options, "~> 1.1"},
      {:opentelemetry_api, "~> 1.4"},

      # --- A2UI, optional ------------------------------------------------------------
      # `Rows` and `Tables` call `AshA2ui.Manifest.visible?/2` and
      # `filter_input/1` — pure functions over manifest data — so the table and
      # row generators need it present. `optional: true` keeps it out of the
      # dependency graph of a host driving a plain Phoenix application, and
      # defers to the host's own pin where there is one rather than forcing this
      # version on it.
      #
      # `only: :test` to match `:ash` below, which `ash_a2ui` itself requires
      # unrestricted: an environment that has `ash_a2ui` and not `ash` does not
      # resolve. Everything here is test-only in a host anyway.
      #
      # Deliberately a dependency of the *test harness* on the UI library, never
      # the reverse: `ash_a2ui` must not grow a dependency on
      # `phoenix_test_playwright` and `bandit` in order to be testable.
      {:ash_a2ui, github: "lukegalea/ash_a2ui", optional: true, only: :test},

      # --- Journeys, optional --------------------------------------------------------
      # `AshBrowserTests.Journeys` runs the journeys a host declares with
      # `ash_journeys` and writes its run manifests. A host with journeys declares
      # `ash_journeys` itself (its journeys live in its own code); a host without
      # them never compiles a journey test and needs nothing here. The dependency
      # points one way: `ash_journeys` never depends on this package.
      #
      # Not `only: :test`, unlike `ash_a2ui`: a host compiles this package as a
      # dependency, in `:prod`, where an `only: :test` dependency is not in its
      # code path, and `AshBrowserTests.Journeys` is compiled only when
      # `AshJourneys` is there to compile against. So `ash`, which it requires,
      # is optional in every environment too (`fixture_deps/0`).
      {:ash_journeys, github: "lukegalea/ash_journeys", optional: true}
    ] ++ telemetry_dep() ++ fixture_deps()
  end

  # The trace helpers read spans from the telemetry package, which lives in the
  # ash_enterprise repository. A host declares it itself; this suite takes it from there,
  # so the trace assertions are tested here and not only in a host.
  defp telemetry_dep do
    [
      {:ash_enterprise_telemetry,
       github: "lukegalea/ash_enterprise", sparse: "telemetry", only: :test}
    ]
  end

  # The fixture application in test/support: a real Postgres resource behind a
  # real LiveView, so the chain assertions run against spans a browser produced.
  defp fixture_deps do
    [
      {:ash, "~> 3.0", optional: true},
      {:ash_postgres, "~> 2.6", only: :test},
      {:oban, "~> 2.19", only: :test},
      {:postgrex, ">= 0.0.0", only: :test}
    ]
  end
end
