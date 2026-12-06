defmodule Credo.Smell.Predicate.AtomCreationCall do
  @moduledoc """
  **ATC – Atom Creation Call** (new; widens the group's `DAC`).

  The unit is a call to a function that creates atoms –
  `String.to_atom/1`, `List.to_atom/1`, `:erlang.binary_to_atom/1,2`,
  `:erlang.list_to_atom/1`, `Module.concat/1,2`, `Jason`/`Poison`
  `decode(!)/2` with `keys: :atoms`, and the interpolated atom
  `:"user_\#{id}"` (which is a `:erlang.binary_to_atom/2` call in the AST) –
  whose source argument is not a literal. The pipe form
  `id |> String.to_atom()` is handled.
  """
  use Credo.Smell.Predicate,
    key: :atc,
    acronym: "ATC",
    name: "Atom Creation Call",
    origin: :new,
    granularity: :call

  alias Credo.Smell.{AST, AtomCreation, Unit}

  @impl true
  def compute(unit) do
    case Unit.get(unit, :atom_call) do
      nil -> false
      %{mod: [:Module], source: parts} -> Enum.any?(parts, &(not AtomCreation.static?(&1)))
      %{source: parts} -> Enum.any?(parts, &(not AST.literal?(&1)))
    end
  end
end
