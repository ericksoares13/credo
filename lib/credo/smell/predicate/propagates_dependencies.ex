defmodule Credo.Smell.Predicate.PropagatesDependencies do
  @moduledoc """
  **PROP – PROPagates dependencies** (group, widened).

  The `quote` of `__using__/1` injects `import`, `require` or `alias` into the
  caller: a hidden dependency. The group's rule looked only at `import`
  (`PROP₀`, fact `import_only: true`).
  """
  use Credo.Smell.Predicate,
    key: :prop,
    acronym: "PROP",
    name: "PROPagates dependencies",
    origin: :group,
    granularity: :use

  alias Credo.Smell.{Unit, UseFacts}

  @impl true
  def compute(unit), do: propagates?(Unit.get(unit, :using), [:import, :require, :alias])

  @doc false
  def propagates?(using, directives) do
    UseFacts.quotes_any?(using, fn
      {d, _, [_ | _]} -> d in directives
      _ -> false
    end)
  end
end
