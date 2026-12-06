defmodule Credo.Smell.Predicate.BoundedInput do
  @moduledoc """
  **BND – Bounded input** (new; exclusion).

  True when the atom can only come from a bounded set: the source argument is
  made only of literals, module attributes, aliases and `__MODULE__` (e.g.
  `"\#{@prefix}_id"`), or every variable in it is restricted by an `in` guard
  over a literal list or a module attribute in the enclosing clause or arm
  (`when kind in ~w(a b c)`, `when kind in @kinds`).

  Extension found on ExSmell-Gold: values derived from atoms that already
  exist (`Module.split/1`, `Atom.to_string/1`, `inspect/1` in the source
  expression or its pipe chain) are bounded too.
  """
  use Credo.Smell.Predicate,
    key: :bnd,
    acronym: "BND",
    name: "Bounded input",
    origin: :new,
    granularity: :call

  alias Credo.Smell.{AST, AtomCreation, Unit}

  @impl true
  def compute(unit) do
    case Unit.get(unit, :atom_call) do
      nil ->
        false

      %{source: parts} ->
        guarded = guarded_vars(unit.ancestors)

        Enum.all?(parts, fn part ->
          AtomCreation.static?(part) or AtomCreation.derived_from_existing_atom?(part) or
            (AST.vars(part) != MapSet.new() and MapSet.subset?(AST.vars(part), guarded) and
               only_vars_and_static?(part))
        end)
    end
  end

  defp only_vars_and_static?(part) do
    AST.var?(part) or
      AtomCreation.static?(Macro.prewalk(part, fn n -> if AST.var?(n), do: "", else: n end))
  end

  # variables restricted by `v in [...]` / `v in @attr` in an enclosing guard
  defp guarded_vars(ancestors) do
    ancestors
    |> Enum.flat_map(fn
      {{op, _, [{:when, _, [_, guard]} | _]}, _} when op in [:def, :defp] -> [guard]
      {{:->, _, [[{:when, _, [_, guard]}], _]}, _} -> [guard]
      _ -> []
    end)
    |> Enum.flat_map(&in_guards/1)
    |> MapSet.new()
  end

  defp in_guards(guard) do
    {_, acc} =
      Macro.prewalk(guard, [], fn
        {:in, _, [v, set]} = n, acc ->
          if AST.var?(v) and (AST.literal?(set) or AST.attr_read?(set)),
            do: {n, [AST.var_name(v) | acc]},
            else: {n, acc}

        n, acc ->
          {n, acc}
      end)

    acc
  end
end
