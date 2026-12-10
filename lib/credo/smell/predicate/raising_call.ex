defmodule Credo.Smell.Predicate.RaisingCall do
  @moduledoc """
  **RCALL – call to a Raising function** (group, widened to the project).

  The protected body calls `Mod.fun(...)` where `fun` is a function of a
  module of the project whose body contains `raise`. The module is matched by
  alias suffix (`Processor.charge` matches `Billing.Processor`).

  The group's rule looked only at modules of the same file (`RCALL₀`,
  `Credo.Smell.Predicate.RaisingCallSameFile`); this version uses the project
  index, so the definer and the caller can live in different files.
  """
  use Credo.Smell.Predicate,
    key: :rcall,
    acronym: "RCALL",
    name: "call to a Raising function",
    origin: :group,
    granularity: :rescue

  alias Credo.Smell.{AST, Unit}

  @impl true
  def compute(unit),
    do: calls_raiser?(unit, (unit.project.index && unit.project.index.raisers) || [])

  @doc "`true` if the protected body of the unit calls one of `raisers`."
  def calls_raiser?(unit, raisers) do
    unit
    |> Unit.get(:protected)
    |> AST.any?(fn node ->
      case AST.remote_call(node) do
        {mods, fun, _} ->
          Enum.any?(raisers, fn {full, f} -> f == fun and alias_matches?(mods, full) end)

        nil ->
          false
      end
    end)
  end

  defp alias_matches?(written, full),
    do:
      written != [] and length(written) <= length(full) and
        Enum.take(full, -length(written)) == written
end
