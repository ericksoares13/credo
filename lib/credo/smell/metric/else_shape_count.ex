defmodule Credo.Smell.Metric.ElseShapeCount do
  @moduledoc """
  **NES – Number of Else Shapes** (new).

  Number of distinct *shapes* among the patterns of the `else` of a `with`,
  ignoring catch-all clauses (`_ ->`, `other ->`). Two different shapes mean
  that failures coming from different steps were flattened into the same
  block, which is what the catalog's refactoring undoes.

  Shape of a pattern (`x = p` uses `p`; guards are ignored):

    * tuple → arity and tag (`{:error, _}`, `{:error, :timeout}` and
      `{:error, reason}` are the same shape). Distinguishing the other elements
      (as first proposed in the review) counted the idiom
      `{:error, :expected} -> ...; {:error, reason} -> ...` as two shapes and
      produced false positives on ExSmell-Gold;
    * atom literal → the atom itself (`:error`, `nil`);
    * struct → the struct alias; map, list, binary, number → their kind.
  """
  use Credo.Smell.Metric,
    key: :nes,
    acronym: "NES",
    name: "Number of Else Shapes",
    origin: :new,
    granularity: :with

  alias Credo.Smell.AST

  @impl true
  def compute(unit) do
    {_, _, else_arms} = AST.with_parts(unit.node)

    else_arms
    |> Enum.map(&arm_pattern/1)
    |> Enum.map(&shape/1)
    |> Enum.reject(&(&1 == :catch_all))
    |> Enum.uniq()
    |> length()
  end

  defp arm_pattern({:->, _, [[p], _]}), do: p
  defp arm_pattern({:->, _, [[p | _], _]}), do: p
  defp arm_pattern(_), do: nil

  @doc "Shape of a pattern (see moduledoc)."
  def shape({:when, _, [p | _]}), do: shape(p)

  def shape({:=, _, [a, b]}) do
    if AST.var?(a), do: shape(b), else: shape(a)
  end

  def shape({tag, _}), do: tuple_shape(tag, 2)
  def shape({:{}, _, [tag | _] = elems}), do: tuple_shape(tag, length(elems))
  def shape({:%, _, [struct, _]}), do: {:struct, Macro.to_string(struct)}
  def shape({:%{}, _, _}), do: :map
  def shape({:<<>>, _, _}), do: :binary
  def shape({:^, _, _}), do: :pinned
  def shape(list) when is_list(list), do: :list
  def shape(b) when is_binary(b), do: :binary
  def shape(n) when is_number(n), do: :number
  def shape(atom) when is_atom(atom), do: {:atom, atom}
  def shape(other), do: if(AST.var?(other), do: :catch_all, else: :other)

  defp tuple_shape(tag, arity), do: {:tuple, arity, if(is_atom(tag), do: tag, else: :_)}
end
