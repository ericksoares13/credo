defmodule Credo.Smell.Metric.ElseShapeCount do
  @moduledoc """
  **NES – Number of Else Shapes** (new).

  Number of distinct *shapes* among the patterns of the `else` of a `with`,
  ignoring catch-all clauses (`_ ->`, `other ->`). Two different shapes mean
  that failures coming from different steps were flattened into the same
  block, which is what the catalog's refactoring undoes.

  Shape of a pattern (`x = p` uses `p`; guards are ignored):

    * tuple → arity and tag (`{:error, _}`) with the `:coarse` granularity
      (default); with `:fine` (as written in the review) also the *kind* of
      the other elements, so `{:error, _}` and `{:error, :atom}` are different
      shapes while `{:error, :timeout}` and `{:error, :not_found}` are the
      same. On ExSmell-Gold `:fine` counted the idiom
      `{:error, :expected} -> ...; {:error, reason} -> ...` as two shapes
      (FP), `:coarse` did not, with the same recall;
    * atom literal → the atom itself (`:error`, `nil`);
    * struct → the struct alias; map, list, binary, number → their kind.

  The granularity is the unit fact `:nes_shape` (`:fine` or `:coarse`).
  """
  use Credo.Smell.Metric,
    key: :nes,
    acronym: "NES",
    name: "Number of Else Shapes",
    origin: :new,
    granularity: :with

  alias Credo.Smell.{AST, Unit}

  @impl true
  def compute(unit) do
    {_, _, else_arms} = AST.with_parts(unit.node)
    mode = Unit.get(unit, :nes_shape) || :coarse

    else_arms
    |> Enum.map(&arm_pattern/1)
    |> Enum.map(&shape(&1, mode))
    |> Enum.reject(&(&1 == :catch_all))
    |> Enum.uniq()
    |> length()
  end

  defp arm_pattern({:->, _, [[p], _]}), do: p
  defp arm_pattern({:->, _, [[p | _], _]}), do: p
  defp arm_pattern(_), do: nil

  @doc "Shape of a pattern (see moduledoc)."
  def shape({:when, _, [p | _]}, mode), do: shape(p, mode)

  def shape({:=, _, [a, b]}, mode) do
    if AST.var?(a), do: shape(b, mode), else: shape(a, mode)
  end

  def shape({a, b}, mode), do: tuple_shape([a, b], mode)
  def shape({:{}, _, elems}, mode) when is_list(elems), do: tuple_shape(elems, mode)
  def shape({:%, _, [struct, _]}, _), do: {:struct, Macro.to_string(struct)}
  def shape({:%{}, _, _}, _), do: :map
  def shape({:<<>>, _, _}, _), do: :binary
  def shape({:^, _, _}, _), do: :pinned
  def shape(list, _) when is_list(list), do: :list
  def shape(b, _) when is_binary(b), do: :binary
  def shape(n, _) when is_number(n), do: :number
  def shape(atom, _) when is_atom(atom), do: {:atom, atom}
  def shape(other, _), do: if(AST.var?(other), do: :catch_all, else: :other)

  defp tuple_shape([tag | rest], mode) do
    tag_shape = if is_atom(tag), do: tag, else: :_
    base = {:tuple, length(rest) + 1, tag_shape}

    case mode do
      :coarse -> base
      :fine -> List.to_tuple(Tuple.to_list(base) ++ [Enum.map(rest, &kind/1)])
    end
  end

  defp kind(p) do
    cond do
      AST.var?(p) -> :any
      is_atom(p) -> :atom
      is_binary(p) -> :binary
      is_number(p) -> :number
      match?({:%, _, _}, p) -> :struct
      match?({:%{}, _, _}, p) -> :map
      is_list(p) -> :list
      match?({_, _}, p) or match?({:{}, _, _}, p) -> :tuple
      true -> :other
    end
  end
end
