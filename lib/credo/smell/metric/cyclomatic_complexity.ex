defmodule Credo.Smell.Metric.CyclomaticComplexity do
  @moduledoc """
  **CC – Cyclomatic Complexity** (traditional, McCabe).

  Two counting variants, chosen with the unit fact `:cc_variant`
  (checks expose it as a parameter):

    * `:credo` (default) – exactly `Credo.Check.Refactor.CyclomaticComplexity`:
      `def` +1; `if`, `unless`, `for`, `try`, `and`, `or`, `&&`, `||` +1 each;
      `case`/`cond` +1 per clause. This is the counting used to calibrate the
      `HIGH = 8` threshold, so it is kept as the default.
    * `:extended` – also counts what the Credo variant ignores in Elixir:
      `receive` (+1 per clause), `with` (+1 per `<-` step and per `else`
      clause), multi-clause `fn` (+1 per extra clause) and `rescue`/`catch`
      clauses (+1 each). `and`/`or`/`&&`/`||` in guards are already counted by
      the Credo variant, because it walks the whole definition.

  The review asks to document how CC is counted in Elixir and whether it
  matches Credo's; `:extended` lets both be compared on the same data.
  """
  use Credo.Smell.Metric,
    key: :cc,
    acronym: "CC",
    name: "Cyclomatic Complexity",
    origin: :traditional,
    granularity: :function_clause

  alias Credo.Smell.{AST, Unit}

  @impl true
  def compute(unit) do
    case Unit.get(unit, :cc_variant) || :credo do
      :credo -> credo(unit.node)
      :extended -> credo(unit.node) + extra(unit.node)
    end
  end

  @doc "Credo's own count (`Credo.Check.Refactor.CyclomaticComplexity.complexity_for/1`)."
  def credo(node), do: round(Credo.Check.Refactor.CyclomaticComplexity.complexity_for(node))

  @doc "Decision points that the Credo variant does not count."
  def extra(node) do
    {_, n} =
      Macro.prewalk(node, 0, fn
        {:receive, _, args} = n, acc when is_list(args) ->
          {n, acc + length(AST.arms(Keyword.get(AST.block_opts(args), :do)))}

        {:with, _, _} = n, acc ->
          {clauses, _do, else_arms} = AST.with_parts(n)
          steps = Enum.count(clauses, &match?({:<-, _, _}, &1))
          {n, acc + steps + length(else_arms)}

        {:fn, _, clauses} = n, acc when is_list(clauses) ->
          {n, acc + max(length(clauses) - 1, 0)}

        {:try, _, args} = n, acc when is_list(args) ->
          opts = AST.block_opts(args)
          {n, acc + length(AST.arms(opts[:rescue])) + length(AST.arms(opts[:catch]))}

        {op, _, [_head, opts]} = n, acc when op in [:def, :defp] and is_list(opts) ->
          # implicit try: def ... rescue ... end
          {n, acc + length(AST.arms(opts[:rescue])) + length(AST.arms(opts[:catch]))}

        n, acc ->
          {n, acc}
      end)

    n
  end
end
