defmodule Credo.Smell.Predicate.MigrationModule do
  @moduledoc "**MIG – MIGration module** (group): the module has `use Ecto.Migration`."
  use Credo.Smell.Predicate,
    key: :mig,
    acronym: "MIG",
    name: "MIGration module",
    origin: :group,
    granularity: :module

  @impl true
  def compute(unit), do: Credo.Smell.Migration.migration?(unit.node)
end
