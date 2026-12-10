defmodule Credo.Smell.Predicate.RaisingCallSameFile do
  @moduledoc """
  **RCALL₀ – group rule: call to a raising function of the same file** (group).

  Like `RCALL`, but only functions of modules defined in the same file count.
  """
  use Credo.Smell.Predicate,
    key: :rcall0,
    acronym: "RCALL₀",
    name: "call to a Raising function of the same file",
    origin: :group,
    granularity: :rescue

  alias Credo.Smell.Project
  alias Credo.Smell.Predicate.RaisingCall

  @impl true
  def compute(unit) do
    RaisingCall.calls_raiser?(
      unit,
      unit.source_file |> Credo.SourceFile.ast() |> Project.raisers()
    )
  end
end
