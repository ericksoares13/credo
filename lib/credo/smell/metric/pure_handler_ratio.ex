defmodule Credo.Smell.Metric.PureHandlerRatio do
  @moduledoc """
  **PHR – Pure Handler Ratio** (new; replaces the group's "state never
  changes").

  Fraction of the `handle_call/3` and `handle_cast/2` clauses that do not change the state and
  have no side effect (see `Credo.Smell.GenServerFacts.side_effect?/1`): they
  only compute over the message, possibly reading a state that never changes
  (a configuration loaded in `init/1`, which a module attribute or
  `:persistent_term` would hold just as well).

  The stricter reading ("does not even read the state") missed 11 of the 50
  positives on ExSmell-Gold, all of them read-only configuration servers.
  """
  use Credo.Smell.Metric,
    key: :phr,
    acronym: "PHR",
    name: "Pure Handler Ratio",
    origin: :new,
    granularity: :module

  alias Credo.Smell.{AST, Flow, GenServerFacts}

  @impl true
  def compute(unit) do
    case GenServerFacts.clauses(unit.node, :handle_call) ++
           GenServerFacts.clauses(unit.node, :handle_cast) do
      [] -> 0.0
      clauses -> Enum.count(clauses, &pure?/1) / length(clauses)
    end
  end

  @doc "`true` if the clause returns the state unchanged and has no side effect."
  def pure?(clause) do
    body = AST.def_body(clause)
    state = GenServerFacts.state_var(clause)

    not GenServerFacts.side_effect?(body) and
      body |> Flow.returns() |> Enum.all?(fn {expr, _} -> returns_state?(expr, state) end)
  end

  defp returns_state?({:{}, _, [:reply, _value, s | _]}, state), do: same?(s, state)
  defp returns_state?({:noreply, s}, state), do: same?(s, state)
  defp returns_state?(_, _), do: false

  # `_` as the state parameter: whatever is returned, the incoming state is unused
  defp same?(_s, nil), do: true
  defp same?(s, state), do: AST.var?(s) and AST.var_name(s) == state
end
