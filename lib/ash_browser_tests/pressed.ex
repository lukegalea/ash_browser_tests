defmodule AshBrowserTests.Pressed do
  @moduledoc """
  Pressing an act the page pins (`pinned_acts` of an `AshA2ui` surface, `press` of
  `AshJourneys`), and measuring what the page answered.

  The act is found by its manifest `selector`, through shadow roots, never by its text.
  What a press does is one of:

    * `:pressed`: the control was usable, was clicked (and its prompt filled and confirmed,
      when the act asks for one), and the page showed no refusal after it settled;
    * `{:refused, why}`: the page turned the act down, and `why` is what it said. The
      page refuses in two places, both measured here: the act's own control is
      `aria-disabled` or `disabled` (the page knew it would refuse, said so in words, and
      sent nothing), or the control was usable and the press was answered by an alert
      that carries words (the server refused it);
    * `{:not_offered, status}`: the act is not on the page for the person (`:absent` or
      `:hidden`), which is neither a press nor a refusal the page worded.

  Nothing here says what a journey expected: `AshBrowserTests.Journeys` fails the run when
  a press that was expected to be refused was `:pressed`, and when one that was not
  expected to be refused was anything else.
  """

  alias AshBrowserTests.Anchors
  alias AshBrowserTests.Browser
  alias AshBrowserTests.RowActions
  alias AshBrowserTests.Settle

  @type outcome :: :pressed | {:refused, String.t()} | {:not_offered, :absent | :hidden}

  @doc """
  Presses `act` (a manifest `pinned_acts` entry), giving `values` (by prompt field name)
  to its prompt when it asks for one. Returns the connection and what the page answered.
  """
  @spec press(struct(), map(), keyword()) :: {struct(), outcome()}
  def press(conn, act, values) do
    case Anchors.await_control(conn, nil, act.selector) do
      :ready ->
        conn = click!(conn, act)
        conn = prompt(conn, act, values)
        {conn, _state} = Settle.wait!(conn)
        answered(conn, act)

      # A press on a control the page says it cannot act with is still a press: it says the
      # words and sends nothing, which is what is measured.
      :disabled ->
        said = reasons(conn, act)
        press_disabled(conn, act)
        {conn, {:refused, said}}

      # An act the page does not offer for the record it names is one it would refuse: the bar
      # names the chosen record and says that no act is offered on it. A bar that names no
      # record (nothing chosen, not read yet) says nothing of the act, and is not a refusal.
      status when status in [:absent, :hidden] ->
        case idle_bar(conn) do
          nil -> {conn, {:not_offered, status}}
          words -> {conn, {:refused, words}}
        end
    end
  end

  @doc """
  The HTTP status the page the browser is on was answered with, from its navigation entry
  (`nil` when the browser did not record one).
  """
  @spec door_status(struct()) :: non_neg_integer() | nil
  def door_status(conn) do
    eval(conn, "(performance.getEntriesByType('navigation')[0] || {}).responseStatus || null")
  end

  defp idle_bar(conn) do
    expression = """
    (() => {
      #{Browser.walker()}
      const bar = deep(document, "[data-a2ui-pinned-acts][data-state='chosen']").find((el) => !!(el.offsetParent || el.getClientRects().length))
      if (!bar) return null
      const offered = deep(bar, "[data-a2ui-action]").length
      const words = (bar.querySelector(".on") || bar).textContent.replace(/\\s+/g, " ").trim()
      return offered === 0 ? words : null
    })()
    """

    eval(conn, expression)
  end

  defp press_disabled(conn, act) do
    expression = """
    (() => {
      #{Browser.walker()}
      #{Browser.native()}
      const host = deep(document, #{Jason.encode!(act.selector)})[0]
      if (!host) return false
      native(host).click()
      return true
    })()
    """

    eval(conn, expression)
  end

  defp click!(conn, act) do
    unless Anchors.click(conn, nil, act.selector) do
      raise ExUnit.AssertionError,
        message: "press #{inspect(act.name)}: #{act.selector} could not be clicked"
    end

    conn
  end

  # An act that asks for a prompt opens a dialog; the values go in by the field's own selector,
  # and the confirm control is the act's `confirm_label`. An act that previews its effects asks
  # for a confirmation with no field.
  defp prompt(conn, act, _values) when not is_map_key(act, :confirm), do: conn

  defp prompt(conn, act, values) do
    conn =
      Enum.reduce(Map.get(act, :prompt_fields, []), conn, fn field, conn ->
        case Keyword.fetch(values, field.name) do
          {:ok, value} -> PhoenixTest.fill_in(conn, field.label, with: to_string(value))
          :error -> conn
        end
      end)

    RowActions.confirm(conn, act)
  end

  defp answered(conn, act) do
    case alert(conn) do
      nil -> {conn, :pressed}
      words -> {conn, {:refused, words <> " (" <> to_string(act.name) <> ")"}}
    end
  end

  # What speaks against a disabled act: the words the control is described by.
  defp reasons(conn, act) do
    expression = """
    (() => {
      #{Browser.walker()}
      const host = deep(document, #{Jason.encode!(act.selector)})[0]
      if (!host) return ""
      const target = host.querySelector("button, a") || host
      const ids = (target.getAttribute("aria-describedby") || "").split(/\\s+/).filter(Boolean)
      const root = target.getRootNode()
      const words = ids.map((id) => (root.getElementById(id) || document.getElementById(id) || {}).textContent || "")
      const near = host.closest("ash-admin-refusal")
      const popover = near ? near.textContent : ""
      return (words.join(" ") + " " + popover).replace(/\\s+/g, " ").trim()
    })()
    """

    eval(conn, expression)
  end

  # The words of an alert on the page, if any (a refused act is answered by one).
  defp alert(conn) do
    expression = """
    (() => {
      #{Browser.walker()}
      const shown = (el) => !!(el.offsetParent || el.getClientRects().length)
      const alerts = deep(document, '[role="alert"], [data-a2ui-refusal], .alert-error, [data-flash-kind="error"]')
        .filter(shown)
        .map((el) => el.textContent.replace(/\\s+/g, " ").trim())
        .filter((text) => text !== "")
      return alerts.length ? alerts.join(" | ") : null
    })()
    """

    eval(conn, expression)
  end

  defp eval(conn, expression) do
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
