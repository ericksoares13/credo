defmodule Credo.Check.Smell.LowLevel.UnnecessaryMacros do
  use Credo.Smell.Check,
    id: "EXS1005",
    smell: "Unnecessary Macros",
    catalog: :low_level_concerns,
    gold: "unnecessary_macros",
    granularity: :macro,
    default_strategy: :refined,
    explanations: [
      check: """
      A macro whose arguments are only used as values does exactly what a
      function would do, with the costs of a macro.

      Strategies:

          base    = UM₀                  (research group: only simple unquotes)
          refined = VAL ∧ ¬GEN ∧ ¬CTX

      `VAL` – every argument is unquoted in value position, as a function
      would use it; `GEN` – the quote injects definitions or directives
      (`def`, `import`, `alias`, an attribute definition...); `CTX` – the quote
      calls a function resolved in the caller's context (an imported DSL such
      as Ecto's `field/3`). The last two are what makes a macro necessary.

      `__using__/1`, `__before_compile__/1` and `__after_compile__/2` must be
      macros and are not analysed.
      """
    ]

  alias Credo.Smell.Predicate.{
    CallerContextCall,
    GeneratesDefinitions,
    SimpleUnquoteBody,
    ValuePositionArguments
  }

  @hooks [:__using__, :__before_compile__, :__after_compile__]

  @impl Credo.Smell.Check
  def strategies do
    [
      base: pred(SimpleUnquoteBody),
      refined:
        all([
          pred(ValuePositionArguments),
          negate(pred(GeneratesDefinitions)),
          negate(pred(CallerContextCall))
        ])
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
