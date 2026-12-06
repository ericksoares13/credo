defmodule Credo.Check.Smell.LowLevel.UnnecessaryMacros do
  use Credo.Smell.Check,
    id: "EXS1005",
    smell: "Unnecessary Macros",
    catalog: :low_level_concerns,
    gold: "unnecessary_macros",
    granularity: :macro,
    default_strategy: :ctx,
    project_wide: true,
    explanations: [
      check: """
      A macro whose arguments are only used as values, evaluated always and
      once, does exactly what a function would do, with the costs of a macro.

      Strategies (review, section 5):

          base    = QO ∧ UM₀
          refined = QO ∧ VAL ∧ ¬LAZY ∧ ¬CMAN ∧ ¬GEN ∧ ¬GRD
          ctx     = refined ∧ ¬CTX

      `QO` (quote only) and `VAL` (arguments in value position) describe a
      macro that behaves like a function; the exclusions are what makes a
      macro necessary: lazy or conditional evaluation (`LAZY`), treating the
      arguments as code (`CMAN`), generating definitions (`GEN`) and use in
      guards (`GRD`, relational: the check runs on all source files). `CTX`
      (new, found on ExSmell-Gold) also excludes quotes that call a function
      resolved in the caller's context, such as an imported DSL.

      `__using__/1`, `__before_compile__/1` and `__after_compile__/2` must be
      macros and are not analysed.
      """
    ]

  alias Credo.Smell.Predicate.{
    CallerContextCall,
    CodeManipulation,
    GeneratesDefinitions,
    GuardUsage,
    LazyEvaluation,
    QuoteOnly,
    SimpleUnquoteBody,
    ValuePositionArguments
  }

  @hooks [:__using__, :__before_compile__, :__after_compile__]

  @impl Credo.Smell.Check
  def strategies do
    refined = [
      pred(QuoteOnly),
      pred(ValuePositionArguments),
      negate(pred(LazyEvaluation)),
      negate(pred(CodeManipulation)),
      negate(pred(GeneratesDefinitions)),
      negate(pred(GuardUsage))
    ]

    [
      base: all([pred(QuoteOnly), pred(SimpleUnquoteBody)]),
      refined: all(refined),
      ctx: all(refined ++ [negate(pred(CallerContextCall))])
    ]
  end

  @impl Credo.Smell.Check
  def units(source_file, project, _params) do
    lines = Credo.SourceFile.lines(source_file)

    source_file
    |> Credo.SourceFile.ast()
    |> AST.collect(fn node, _ -> AST.def?(node, [:defmacro, :defmacrop]) end)
    |> Enum.reject(fn {node, _} -> AST.def_name(node) in @hooks end)
    |> Enum.map(fn {node, anc} ->
      Credo.Smell.Check.unit(source_file, project, :macro, node, anc,
        lines: lines,
        trigger: Credo.Smell.Check.trigger(AST.def_name(node))
      )
    end)
  end

  @impl Credo.Smell.Check
  def message(unit, _strategy, _values) do
    "Macro #{unit.trigger} only uses its arguments as values; a function would do the same."
  end
end
