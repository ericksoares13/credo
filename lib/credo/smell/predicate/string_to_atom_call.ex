defmodule Credo.Smell.Predicate.StringToAtomCall do
  @moduledoc """
  **DAC₀ – group rule of Dynamic Atom Creation** (group).

  The research group's preliminary predicate, kept as the base strategy:
  a call `String.to_atom/1` written with one explicit argument that is not a
  literal. It does not see the pipe form (zero arguments in the AST), the
  other atom-creating functions, or the context of the call.
  """
  use Credo.Smell.Predicate,
    key: :dac0,
    acronym: "DAC₀",
    name: "String.to_atom with non-literal argument",
    origin: :group,
    granularity: :call

  alias Credo.Smell.AST

  @impl true
  def compute(unit) do
    case AST.remote_call(unit.node) do
      {[:String], :to_atom, [arg]} -> not AST.literal?(arg)
      _ -> false
    end
  end
end
