defmodule Credo.Smell.Predicate.BootstrapCode do
  @moduledoc """
  **BOOT – BOOTstrap code** (group, widened).

  The function is start-up code, where reading the application environment is
  legitimate: `start/2`, `init/1`, `child_spec/1`, or any function of a
  `Mix.Tasks.*` module. The group's rule excluded `start/2` and `init/1`.
  """
  use Credo.Smell.Predicate,
    key: :boot,
    acronym: "BOOT",
    name: "BOOTstrap code",
    origin: :group,
    granularity: :function_clause

  alias Credo.Smell.AST

  @impl true
  def compute(unit) do
    AST.def_name(unit.node) in [:start, :init, :child_spec] or
      Enum.any?(unit.ancestors, fn
        {{:defmodule, _, [{:__aliases__, _, [:Mix, :Tasks | _]} | _]}, _} -> true
        _ -> false
      end)
  end
end
