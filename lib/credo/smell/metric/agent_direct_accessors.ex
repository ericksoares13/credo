defmodule Credo.Smell.Metric.AgentDirectAccessors do
  @moduledoc """
  **ADA – Agent Direct Accessors** (new).

  Number of modules of the project, other than test modules, that call
  `Agent.get/update/get_and_update/cast` directly without owning an Agent
  (they neither start one nor `use Agent`). The Agent's state is then spread
  across the code instead of being wrapped by one module.
  """
  use Credo.Smell.Metric,
    key: :ada,
    acronym: "ADA",
    name: "Agent Direct Accessors",
    origin: :new,
    granularity: :module

  @impl true
  def compute(unit) do
    unit.project.index.agents
    |> Enum.reject(&(&1.owner or &1.test))
    |> Enum.map(& &1.module)
    |> Enum.uniq()
    |> length()
  end
end
