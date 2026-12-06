defmodule Credo.Smell.Metric.NameComponentLength do
  @moduledoc """
  **NCL – number of segments of the module name** (group; meaning assumed by
  the review, to be confirmed by the group).

  `Foo` = 1, `Utils.Foo` = 2. Short names without a namespace are the ones that
  collide with dependencies and client code.
  """
  use Credo.Smell.Metric,
    key: :ncl,
    acronym: "NCL",
    name: "Name Component Length",
    origin: :group,
    granularity: :module

  alias Credo.Smell.Unit

  @impl true
  def compute(unit), do: length(Unit.get(unit, :module).name)
end
