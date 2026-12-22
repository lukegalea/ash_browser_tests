defmodule AshBrowserTests.SerialFilesGuardTest do
  # The checks are ScopedEnv.Guard.Case's (plain file reads, no database). Every list only
  # shrinks: make a file async, or move its write to ScopedEnv.Test, then delete its line.
  use ScopedEnv.Guard.Case,
    # Serial test files when the guard went in.
    serial_seed: ~w(
      test/ash_browser_tests/journey_spa_test.exs
      test/ash_browser_tests/live_backends_test.exs
      test/ash_browser_tests/operated_test.exs
      test/ash_browser_tests/sandbox_hook_test.exs
    ),
    # Async files that still write node-global state.
    global_write_allow: ~w(
      test/ash_browser_tests/reporter_test.exs
    )
end
