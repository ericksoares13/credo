defmodule Credo.Smell.Predicate.GenServerModule do
  @moduledoc "**GS – GenServer module** (group): the module has `use GenServer` and defines `handle_call/3`."
  use Credo.Smell.Predicate,
    key: :gs,
    acronym: "GS",
    name: "GenServer module",
    origin: :group,
    granularity: :module

  alias Credo.Smell.GenServerFacts

  @impl true
  def compute(unit),
    do:
      GenServerFacts.gen_server?(unit.node) and
        GenServerFacts.clauses(unit.node, :handle_call) != []
end
