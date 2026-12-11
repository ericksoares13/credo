defmodule Credo.Smell.Predicate.OptionsIgnored do
  @moduledoc """
  **NOPT – No OPTions used** (group).

  The `__using__/1` macro ignores its argument (`_opts`, `_`, or a variable
  never used), so the `use` call cannot be configuring anything.
  """
  use Credo.Smell.Predicate,
    key: :nopt,
    acronym: "NOPT",
    name: "No OPTions used",
    origin: :group,
    granularity: :use

  alias Credo.Smell.{AST, Unit}

  @impl true
  def compute(unit) do
    using = Unit.get(unit, :using)

    case AST.def_params(using) do
      [param] ->
        names = param |> AST.vars() |> Enum.reject(&String.starts_with?(Atom.to_string(&1), "_"))
        used = using |> AST.def_body() |> AST.vars()
        Enum.all?(names, &(not MapSet.member?(used, &1)))

      _ ->
        true
    end
  end
end
