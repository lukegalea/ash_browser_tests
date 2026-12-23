defmodule AshBrowserTests.PressedTest do
  use AshBrowserTests.Case, async: true

  alias AshBrowserTests.Pressed

  # The page the acts are pressed on is built in the browser, outside the LiveView's own container,
  # so a patch cannot remove it: what is measured is `Pressed`'s reading of the controls, not a
  # page of the fixture.
  defp draw(conn, html) do
    PhoenixTest.Playwright.evaluate(
      conn,
      "document.body.insertAdjacentHTML('beforeend', #{Jason.encode!(html)})"
    )

    conn
  end

  defp act(name), do: %{name: name, selector: "[data-act='#{name}']"}

  setup %{conn: conn} do
    %{conn: conn |> visit("/plain") |> assert_connected()}
  end

  describe "press/3" do
    test "a usable act is clicked, and a page that shows no refusal after it has taken it", %{
      conn: conn
    } do
      conn =
        draw(
          conn,
          ~S|<button data-act="approve" onclick="document.body.dataset.pressed = 'yes'">Approve</button>|
        )

      assert {_conn, :pressed} = Pressed.press(conn, act(:approve), [])
      assert Pressed.door_status(conn) == 200
    end

    test "a usable act answered by an alert is a refusal that carries the alert's words", %{
      conn: conn
    } do
      conn =
        draw(
          conn,
          ~S|<button data-act="approve" onclick="document.body.insertAdjacentHTML('beforeend', '<p role=alert>Not while it is running</p>')">Approve</button>|
        )

      assert {_conn, {:refused, words}} = Pressed.press(conn, act(:approve), [])
      assert words =~ "Not while it is running"
      assert words =~ "approve"
    end

    test "a disabled act is a refusal that carries the words it is described by", %{conn: conn} do
      conn =
        draw(
          conn,
          ~S|<span id="why">A second person must approve</span><button data-act="approve" disabled aria-describedby="why">Approve</button>|
        )

      assert {_conn, {:refused, words}} = Pressed.press(conn, act(:approve), [])
      assert words =~ "A second person must approve"
    end

    test "an act the page does not draw, beside a bar that names a chosen record and offers nothing, is a refusal",
         %{conn: conn} do
      conn =
        draw(
          conn,
          ~S|<div data-a2ui-pinned-acts data-state="chosen"><p class="on">Nothing is offered on this mission</p></div>|
        )

      assert {_conn, {:refused, "Nothing is offered on this mission"}} =
               Pressed.press(conn, act(:approve), [])
    end

    test "an act the page does not draw, with no bar that names a record, is not offered and is not a refusal",
         %{conn: conn} do
      assert {_conn, {:not_offered, :absent}} = Pressed.press(conn, act(:approve), [])
    end
  end

  describe "door_status/1" do
    test "is the status the page was answered with", %{conn: conn} do
      assert conn |> visit("/ok") |> Pressed.door_status() == 200
    end
  end
end
