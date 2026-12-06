defmodule Credo.Smell.Predicate.CodeManipulation do
  @moduledoc """
  **CMAN – Code MANipulation** (new; exclusion).

  The macro treats its arguments as code: it calls `Macro.*` or `Code.*`,
  uses `var!/1,2` or `__CALLER__`, or puts a parameter in name or pattern
  position (function name, call target, left side of `=`, `->` head, ...).
  """
  use Credo.Smell.Predicate,
    key: :cman,
    acronym: "CMAN",
    name: "Code MANipulation",
    origin: :new,
    granularity: :macro

  alias Credo.Smell.{AST, MacroFacts}

  @impl true
  def compute(unit) do
    node = unit.node

    AST.any?(node, fn n ->
      match?({:var!, _, [_ | _]}, n) or match?({:__CALLER__, _, ctx} when is_atom(ctx), n) or
        case AST.remote_call(n) do
          {[mod], _, _} when mod in [:Macro, :Code] -> true
          _ -> false
        end
    end) or
      node |> MacroFacts.param_unquotes() |> Enum.any?(&(not MacroFacts.value_position?(&1)))
  end
end
