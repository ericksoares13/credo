defmodule Credo.Smell.Strategy do
  @moduledoc """
  Detection strategies (Marinescu, 2004): rules that compose metrics compared
  with thresholds and AST predicates using `∧`, `∨` and `¬`.

      import Credo.Smell.Strategy
      alias Credo.Smell.Metric.{LinesOfCode, CyclomaticComplexity}

      all([
        metric(LinesOfCode, :>=, :high),
        metric(CyclomaticComplexity, :>=, :high)
      ])

  Thresholds are symbolic (`:low`, `:mid`, `:high`) and resolved at evaluation
  time from a keyword list keyed by the metric's `key/0`, e.g.
  `[loc: [high: 33], cc: [high: 8]]`, so each rule stays recalibratable on a
  different corpus (Fontana et al., 2015). A literal number may also be used.

  `evaluate/3` returns the verdict **and** the value of every metric and
  predicate in the rule, which is what the issue message and the evaluation
  task report.
  """

  alias Credo.Smell.Unit

  @type level :: :low | :mid | :high | number()
  @type t ::
          {:and, [t]}
          | {:or, [t]}
          | {:not, t}
          | {:metric, module(), atom(), level()}
          | {:pred, module()}
          | {:const, boolean()}

  def all(exprs) when is_list(exprs), do: {:and, exprs}
  def any(exprs) when is_list(exprs), do: {:or, exprs}
  def negate(expr), do: {:not, expr}
  def metric(mod, op, level) when op in [:>=, :>, :<=, :<, :==], do: {:metric, mod, op, level}
  def pred(mod), do: {:pred, mod}

  @doc "All measures (metric/predicate modules) used by `expr`, in order of appearance."
  def measures(expr) do
    expr |> do_measures() |> Enum.uniq()
  end

  defp do_measures({op, exprs}) when op in [:and, :or], do: Enum.flat_map(exprs, &do_measures/1)
  defp do_measures({:not, e}), do: do_measures(e)
  defp do_measures({:metric, mod, _, _}), do: [mod]
  defp do_measures({:pred, mod}), do: [mod]
  defp do_measures({:const, _}), do: []

  @doc """
  Evaluates `expr` on `unit`. Returns `{verdict, values}` where `values` maps
  each measure module to its computed value. Every measure is computed once.
  """
  def evaluate(expr, %Unit{} = unit, thresholds) do
    values = Map.new(measures(expr), fn mod -> {mod, mod.compute(unit)} end)
    {eval(expr, values, thresholds), values}
  end

  defp eval({:and, exprs}, v, t), do: Enum.all?(exprs, &eval(&1, v, t))
  defp eval({:or, exprs}, v, t), do: Enum.any?(exprs, &eval(&1, v, t))
  defp eval({:not, e}, v, t), do: not eval(e, v, t)
  defp eval({:const, b}, _, _), do: b
  defp eval({:pred, mod}, v, _), do: Map.fetch!(v, mod) == true

  defp eval({:metric, mod, op, level}, v, t) do
    value = Map.fetch!(v, mod)
    limit = threshold!(t, mod, level)
    is_number(value) and apply(Kernel, op, [value, limit])
  end

  @doc "Resolves a symbolic threshold for a metric."
  def threshold!(_thresholds, _mod, level) when is_number(level), do: level

  def threshold!(thresholds, mod, level) do
    case thresholds |> Keyword.get(mod.key(), []) |> Keyword.fetch(level) do
      {:ok, n} ->
        n

      :error ->
        raise ArgumentError,
              "no #{level} threshold configured for metric #{mod.acronym()} (#{mod.key()})"
    end
  end

  # ── Rendering ───────────────────────────────────────────────────────────

  @doc "Renders a rule with the review's notation: `LOC ≥ HIGH ∧ (IAR ≥ MID ∨ RDP)`."
  def to_string(expr), do: render(expr, :top)

  defp render({:and, exprs}, ctx), do: join(exprs, " ∧ ", :and, ctx)
  defp render({:or, exprs}, ctx), do: join(exprs, " ∨ ", :or, ctx)
  defp render({:not, e}, _), do: "¬" <> render(e, :not)
  defp render({:const, b}, _), do: if(b, do: "⊤", else: "⊥")
  defp render({:pred, mod}, _), do: mod.acronym()

  defp render({:metric, mod, op, level}, _) do
    "#{mod.acronym()} #{op_symbol(op)} #{if is_atom(level), do: level |> Atom.to_string() |> String.upcase(), else: level}"
  end

  defp join(exprs, sep, op, ctx) do
    s = Enum.map_join(exprs, sep, &render(&1, op))
    if ctx in [:top, op], do: s, else: "(" <> s <> ")"
  end

  defp op_symbol(:>=), do: "≥"
  defp op_symbol(:<=), do: "≤"
  defp op_symbol(op), do: Atom.to_string(op)

  @doc "Renders computed values: `LOC=45 CC=12 RDP=⊤`."
  def format_values(expr, values) do
    expr
    |> measures()
    |> Enum.map_join(", ", fn mod -> "#{mod.acronym()}=#{format_value(Map.get(values, mod))}" end)
  end

  def format_value(true), do: "⊤"
  def format_value(false), do: "⊥"
  def format_value(f) when is_float(f), do: :erlang.float_to_binary(f, decimals: 2)
  def format_value(other), do: inspect(other)
end
