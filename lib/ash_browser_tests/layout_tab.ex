defmodule AshBrowserTests.LayoutTab do
  @moduledoc """
  Choosing a tab a page's own layout draws (an `l.tab.<column>` anchor of an `AshA2ui` surface): one pane of
  a split page, shown by the control marked `data-a2ui-tab`.

  Such a tab is not a preset: it changes no state of the page's data model, so the runner has no value to
  wait for, as it has for a table's preset tab. What shows that the tab was chosen is the control itself,
  `aria-selected="true"`, so that is what is read, after the click, until it holds or the wait is over.
  """

  alias AshBrowserTests.Anchors
  alias AshBrowserTests.Browser

  @doc """
  Clicks the tab `selector` names and waits for it to be selected. `:ok`, or `{:error, why}` naming what the
  page showed instead.
  """
  @spec select(struct(), String.t()) :: :ok | {:error, String.t()}
  def select(conn, selector) do
    case Anchors.await_control(conn, nil, selector) do
      :ready ->
        Anchors.click(conn, nil, selector)
        selected(conn, selector, System.monotonic_time(:millisecond) + Anchors.wait_ms())

      status ->
        {:error, "the tab is #{status} on the page"}
    end
  end

  defp selected(conn, selector, deadline) do
    case state(conn, selector) do
      "true" ->
        :ok

      other ->
        if System.monotonic_time(:millisecond) < deadline do
          Process.sleep(50)
          selected(conn, selector, deadline)
        else
          {:error, "aria-selected stayed #{inspect(other)} after the click"}
        end
    end
  end

  defp state(conn, selector) do
    expression = """
    (() => {
      #{Browser.walker()}
      const shown = (el) => !!(el.offsetParent || el.getClientRects().length)
      const tab = deep(document, #{Jason.encode!(selector)}).find(shown)
      return tab ? tab.getAttribute("aria-selected") : null
    })()
    """

    parent = self()
    ref = make_ref()
    PhoenixTest.Playwright.evaluate(conn, expression, &send(parent, {ref, &1}))

    receive do
      {^ref, result} -> result
    after
      5_000 -> raise ExUnit.AssertionError, message: "the page did not answer evaluate"
    end
  end
end
