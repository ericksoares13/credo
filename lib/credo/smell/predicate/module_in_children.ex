defmodule Credo.Smell.Predicate.ModuleInChildren do
  @moduledoc """
  **CHL₀ – group rule: the module appears in a children list** (group;
  exclusion).

  The module that contains the start call appears in a list that looks like
  a supervisor's children (`children = [...]`, or the list given to
  `Supervisor.start_link/2`/`Supervisor.init/2`), as `Mod` or `{Mod, arg}`,
  in the same file.
  """
  use Credo.Smell.Predicate,
    key: :chl0,
    acronym: "CHL₀",
    name: "Module in children list",
    origin: :group,
    granularity: :call

  alias Credo.Smell.AST

  @impl true
  def compute(unit) do
    with {{:defmodule, _, [{:__aliases__, _, parts} | _]}, _, _} <-
           AST.nearest(unit.ancestors, &match?({:defmodule, _, _}, &1)) do
      unit.source_file |> Credo.SourceFile.ast() |> AST.any?(&children_list_with?(&1, parts))
    else
      _ -> false
    end
  end

  defp children_list_with?({:=, _, [{:children, _, _}, list]}, parts) when is_list(list),
    do: mentions?(list, parts)

  defp children_list_with?(
         {{:., _, [{:__aliases__, _, [:Supervisor]}, fun]}, _, [list | _]},
         parts
       )
       when fun in [:start_link, :init] and is_list(list),
       do: mentions?(list, parts)

  defp children_list_with?(_, _), do: false

  defp mentions?(list, parts) do
    Enum.any?(list, fn
      {:__aliases__, _, written} -> suffix?(written, parts)
      {{:__aliases__, _, written}, _} -> suffix?(written, parts)
      _ -> false
    end)
  end

  defp suffix?(written, parts), do: written != [] and List.ends_with?(parts, written)
end
