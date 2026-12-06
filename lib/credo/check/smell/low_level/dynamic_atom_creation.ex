defmodule Credo.Check.Smell.LowLevel.DynamicAtomCreation do
  use Credo.Smell.Check,
    id: "EXS1003",
    smell: "Dynamic Atom Creation",
    catalog: :low_level_concerns,
    gold: "dynamic_atom_creation",
    granularity: :call,
    default_strategy: :core,
    base_priority: :high,
    thresholds: [exp: [high: 1]],
    explanations: [
      check: """
      Atoms are not garbage collected; creating them at runtime from unbounded
      input can exhaust the BEAM atom table.

      Strategies (review, section 3):

          base    = DAC₀                (String.to_atom/1 with a non-literal argument)
          refined = ATC ∧ RT ∧ ¬BND
          core    = ATC ∧ ACF ∧ RT ∧ ¬BND

      `ATC` widens the group's predicate to every atom-creating call
      (`List.to_atom/1`, `:erlang.binary_to_atom/1,2`, `Module.concat/1,2`,
      `Jason.decode(keys: :atoms)`, interpolated atoms, the pipe form);
      `RT` keeps only calls that run at runtime (body of `def`/`defp`, outside
      `quote` and `config/`); `BND` excludes bounded input (literals, module
      attributes, variables restricted by an `in` guard, values derived from
      existing atoms). `ACF` keeps only explicit conversion functions
      (`to_atom` family, also as a capture `&String.to_atom/1`), leaving out
      interpolated atoms, `Module.concat` and `keys: :atoms`. `EXP` (Exposure)
      raises the priority when the input comes from a public function
      parameter.
      """
    ]

  alias Credo.Smell.AtomCreation
  alias Credo.Smell.Metric.Exposure

  alias Credo.Smell.Predicate.{
    AtomConversionFunction,
    AtomCreationCall,
    BoundedInput,
    RuntimeContext,
    StringToAtomCall
  }

  @impl Credo.Smell.Check
  def strategies do
    [
      base: pred(StringToAtomCall),
      refined: all([pred(AtomCreationCall), pred(RuntimeContext), negate(pred(BoundedInput))]),
      core:
        all([
          pred(AtomCreationCall),
          pred(AtomConversionFunction),
          pred(RuntimeContext),
          negate(pred(BoundedInput))
        ])
    ]
  end

  @impl Credo.Smell.Check
  def units(source_file, project, _params) do
    lines = Credo.SourceFile.lines(source_file)

    source_file
    |> Credo.SourceFile.ast()
    |> AST.walk([], fn node, anc, acc ->
      case AtomCreation.call(node, anc) do
        nil ->
          acc

        call ->
          trigger = if call.interpolated, do: nil, else: Atom.to_string(call.fun)

          unit =
            Credo.Smell.Check.unit(source_file, project, :call, node, anc,
              lines: lines,
              trigger: Credo.Smell.Check.trigger(trigger),
              data: %{atom_call: call}
            )

          [unit | acc]
      end
    end)
    |> Enum.reverse()
  end

  @impl Credo.Smell.Check
  def message(unit, _strategy, _values) do
    exposure =
      if Exposure.compute(unit) == 1,
        do: " The value comes from a public function parameter.",
        else: ""

    "Atom created at runtime from unbounded input; atoms are never garbage collected." <>
      exposure <> " Prefer String.to_existing_atom/1 or an explicit mapping."
  end
end
