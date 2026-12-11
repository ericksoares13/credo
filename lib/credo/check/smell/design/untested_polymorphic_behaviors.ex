defmodule Credo.Check.Smell.Design.UntestedPolymorphicBehaviors do
  use Credo.Smell.Check,
    id: "EXS2009",
    smell: "Untested Polymorphic Behaviors",
    catalog: :design_related,
    gold: "untested_polymorphic_behaviors",
    granularity: :function_clause,
    default_strategy: :refined,
    explanations: [
      check: """
      A function accepts any type through a protocol (`to_string/1`,
      interpolation, `Enum`...) but only makes sense for some of them: it
      coerces the value and then treats it as a concrete type. Restrict the
      accepted types with guards or document the protocol use.

      Strategies:

          base    = UPB₀                           (research group: untyped parameter reaches dispatch, inspect/1 included)
          refined = COE
      """
    ]

  alias Credo.Smell.Predicate.{CoercionThenSpecialization, UntypedDispatchGroup}

  @impl Credo.Smell.Check
  def strategies do
    [
      base: pred(UntypedDispatchGroup),
      refined: pred(CoercionThenSpecialization)
    ]
  end

  @impl Credo.Smell.Check
  def units(source_file, project, _params) do
    lines = Credo.SourceFile.lines(source_file)

    source_file
    |> Credo.SourceFile.ast()
    |> AST.collect(fn node, _ -> AST.def?(node, [:def, :defp]) and AST.def_body(node) != nil end)
    |> Enum.map(fn {node, anc} ->
      Credo.Smell.Check.unit(source_file, project, :function_clause, node, anc,
        lines: lines,
        trigger: Credo.Smell.Check.trigger(AST.def_name(node))
      )
    end)
  end

  @impl Credo.Smell.Check
  def message(unit, _strategy, _values) do
    "#{unit.trigger} coerces an untyped argument through a protocol and then treats it as a string. " <>
      "Restrict the accepted types with guards or document the protocol."
  end
end
