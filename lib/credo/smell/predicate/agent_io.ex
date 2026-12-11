defmodule Credo.Smell.Predicate.AgentIO do
  @moduledoc "**AIO – Agent I/O** (group): the function given to `Agent.*` has a side effect (I/O, `Logger`, `*Repo`, HTTP, another process)."
  use Credo.Smell.Predicate,
    key: :aio,
    acronym: "AIO",
    name: "Agent I/O",
    origin: :group,
    granularity: :call

  @impl true
  def compute(unit),
    do: Credo.Smell.Predicate.AgentDoesWork.work?(Credo.Smell.Unit.get(unit, :agent_fun), false)
end
