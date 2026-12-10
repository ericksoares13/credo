defmodule Credo.Check.Smell.LowLevel.DynamicAtomCreation do
  use Credo.Smell.Check,
    id: "EXS1003",
    smell: "Dynamic Atom Creation",
    catalog: :low_level_concerns,
    gold: "dynamic_atom_creation",
    granularity: :call,
    default_strategy: :refined,
    base_priority: :high,
    explanations: [
      check: """
      Atoms are not garbage collected; creating them at runtime from unbounded
      input can exhaust the BEAM atom table.

      Strategies:

          base    = DAC₀              (research group: String.to_atom/1 with a non-literal argument)
          refined = ATC ∧ ACF ∧ ¬BND

      `ATC` – a call creates an atom from a non-literal value (also through a
      pipe or a capture such as `&String.to_atom/1`); `ACF` – the call is an
      explicit conversion function (`String.to_atom/1`, `List.to_atom/1`,
      `:erlang.binary_to_atom/1,2`, `:erlang.list_to_atom/1`); `BND` – the
      input is bounded (literals, module attributes, an `in` guard, values
      derived from existing atoms).
      """
    ]

  alias Credo.Smell.AtomCreation

  alias Credo.Smell.Predicate.{
    AtomConversionFunction,
    AtomCreationCall,
    BoundedInput,
    StringToAtomCall
  }

  @impl Credo.Smell.Check
  def strategies do
    [
      base: pred(StringToAtomCall),
      refined:
        all([pred(AtomCreationCall), pred(AtomConversionFunction), negate(pred(BoundedInput))])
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
  def message(_unit, _strategy, _values) do
    "Atom created from unbounded input; atoms are never garbage collected. " <>
      "Prefer String.to_existing_atom/1 or an explicit mapping."
  end
end
