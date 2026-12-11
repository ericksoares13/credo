defmodule Credo.Smell.Predicate.CallbackFunction do
  @moduledoc """
  **CBK – CallBacK** (new; exclusion).

  The function is a callback, whose clauses are dispatch by design: it is
  preceded by `@impl`, or it is named like an OTP/Phoenix callback
  (`handle_call`, `handle_cast`, `handle_info`, `handle_event`,
  `handle_continue`, `init`, `terminate`, `code_change`, `mount`, `render`,
  `call`).
  """
  use Credo.Smell.Predicate,
    key: :cbk,
    acronym: "CBK",
    name: "CallBacK",
    origin: :new,
    granularity: :function

  alias Credo.Smell.{AST, Unit}

  @callbacks ~w(handle_call handle_cast handle_info handle_event handle_continue handle_params handle_in init terminate code_change mount render call)a

  @impl true
  def compute(unit) do
    [first | _] = Unit.get(unit, :clauses)
    AST.def_name(first) in @callbacks or impl_before?(unit, first)
  end

  defp impl_before?(unit, {_, meta, _}) do
    line = meta[:line] || 0

    unit.lines
    |> Enum.filter(fn {no, _} -> no < line and no >= line - 3 end)
    |> Enum.any?(fn {_, text} -> String.trim(text) |> String.starts_with?("@impl") end)
  end
end
