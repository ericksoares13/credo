defmodule Credo.Smell.Predicate.MixedExtraction do
  @moduledoc """
  **MIX – MIXed extraction** (new).

  Some clause of the function both selects on its head (a guard variable or a
  literal inside a pattern) and extracts variables used only in the body, so
  the reader cannot tell at a glance which bindings drive dispatch.
  """
  use Credo.Smell.Predicate,
    key: :mix,
    acronym: "MIX",
    name: "MIXed extraction",
    origin: :new,
    granularity: :function

  alias Credo.Smell.{ClauseExtraction, Unit}

  @impl true
  def compute(unit) do
    unit
    |> Unit.get(:clauses)
    |> Enum.any?(&(ClauseExtraction.selects?(&1) and ClauseExtraction.body_only(&1) != []))
  end
end
