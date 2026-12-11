defmodule Credo.Smell.Predicate.GenericName do
  @moduledoc """
  **GNM – Generic NaMe** (group).

  The function has a generic verb as its name (`process`, `handle`, `run`,
  `execute`, `perform`, `dispatch`, `apply`, `call`, `do`), the group's
  preliminary criterion.
  """
  use Credo.Smell.Predicate,
    key: :gnm,
    acronym: "GNM",
    name: "Generic NaMe",
    origin: :group,
    granularity: :function

  alias Credo.Smell.{AST, Unit}

  @verbs ~w(process handle run execute perform dispatch apply call do)

  @impl true
  def compute(unit) do
    [first | _] = Unit.get(unit, :clauses)
    name = first |> AST.def_name() |> to_string()
    Enum.any?(@verbs, &(name == &1 or String.starts_with?(name, &1 <> "_")))
  end
end
