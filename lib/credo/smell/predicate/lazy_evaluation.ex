defmodule Credo.Smell.Predicate.LazyEvaluation do
  @moduledoc """
  **LAZY – Lazy evaluation** (new; exclusion).

  Some `unquote(param)` sits where it is evaluated conditionally or not at
  all – a branch of `if`/`case`/`cond`/..., inside `fn`, or on the right of a
  short-circuit operator – which a function cannot do (Logger-style macros,
  `unless`-like macros). See `Credo.Smell.MacroFacts.lazy_position?/1`.
  """
  use Credo.Smell.Predicate,
    key: :lazy,
    acronym: "LAZY",
    name: "Lazy evaluation",
    origin: :new,
    granularity: :macro

  alias Credo.Smell.MacroFacts

  @impl true
  def compute(unit),
    do: unit.node |> MacroFacts.param_unquotes() |> Enum.any?(&MacroFacts.lazy_position?/1)
end
