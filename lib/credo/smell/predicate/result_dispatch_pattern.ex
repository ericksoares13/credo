defmodule Credo.Smell.Predicate.ResultDispatchPattern do
  @moduledoc """
  **RDP – Result Dispatch Pattern** (new).

  True when most arms (more than half) of the largest branching structure (see
  `MBA`) match the *shape of a result*: tagged tuples (`{:ok, _}`,
  `{:error, _}`, `{:error, :atom}`, any tuple whose first element is an atom
  literal), bare result atoms (`:ok`, `:error`) or structs of a response
  (`%Tesla.Env{status: ...}`, `%HTTPoison.Response{}`). Catch-all arms
  (`_`, a plain variable, `true` in `cond`) are left out of the count.
  """
  use Credo.Smell.Predicate,
    key: :rdp,
    acronym: "RDP",
    name: "Result Dispatch Pattern",
    origin: :new,
    granularity: :function_clause

  alias Credo.Smell.AST
  alias Credo.Smell.Metric.MaxBranchArms

  @impl true
  def compute(unit) do
    with %{arms: arms} <- MaxBranchArms.largest(unit),
         patterns = arms |> Enum.map(&pattern/1) |> Enum.reject(&catch_all?/1),
         [_ | _] <- patterns do
      Enum.count(patterns, &result_shape?/1) * 2 > length(patterns)
    else
      _ -> false
    end
  end

  defp pattern({:->, _, [[{:when, _, [p | _]}], _]}), do: p
  defp pattern({:->, _, [[p | _], _]}), do: p
  defp pattern(_), do: nil

  defp catch_all?(p), do: AST.var?(p) or p == true or is_nil(p)

  @doc "`true` if a pattern has the shape of an operation result."
  def result_shape?({:=, _, [a, b]}), do: result_shape?(a) or result_shape?(b)
  def result_shape?({tag, _}) when is_atom(tag), do: true
  def result_shape?({:{}, _, [tag | _]}) when is_atom(tag), do: true
  def result_shape?(atom) when atom in [:ok, :error], do: true
  def result_shape?({:%, _, [_struct, _]}), do: true
  def result_shape?(_), do: false
end
