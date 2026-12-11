defmodule Credo.Check.Smell.Design.LargeMessages do
  use Credo.Smell.Check,
    id: "EXS2014",
    smell: "Large Messages",
    catalog: :design_related,
    gold: "large_messages",
    granularity: :call,
    default_strategy: :refined,
    explanations: [
      check: """
      A large collection is sent to another process, and the whole structure
      is copied into the receiver's heap. Send a reference (an id, an ETS
      table, a stream) or let the receiver load the data.

      Strategies:

          base    = VOL₀                 (research group: value from a volume producer)
          refined = VOL ∨ LOAD

      `VOL` – a carried value is a collection built here (`Enum`, `for`,
      `Repo.all`); `LOAD` – a carried value was loaded from another module of
      the application; both also one hop away, through a local function.
      Sending a parameter received from the caller (the catalog's example) is
      not detected: its size is unknown statically.
      """
    ]

  alias Credo.Smell.MessageSend
  alias Credo.Smell.Predicate.{LoadedData, VolumeProducer, VolumeProducerGroup}

  @impl Credo.Smell.Check
  def strategies do
    [
      base: pred(VolumeProducerGroup),
      refined: any([pred(VolumeProducer), pred(LoadedData)])
    ]
  end

  @impl Credo.Smell.Check
  def units(source_file, project, _params) do
    lines = Credo.SourceFile.lines(source_file)

    source_file
    |> Credo.SourceFile.ast()
    |> AST.collect(fn node, _ -> MessageSend.message(node) != nil end)
    |> Enum.map(fn {node, anc} ->
      clause = AST.enclosing_def(anc, [:def, :defp])
      bindings = if clause, do: MessageSend.bindings(clause), else: %{}

      trigger =
        if match?({:send, _, _}, node),
          do: "send",
          else: node |> AST.remote_call() |> elem(1) |> Atom.to_string()

      Credo.Smell.Check.unit(source_file, project, :call, node, anc,
        lines: lines,
        trigger: trigger,
        data: %{message: MessageSend.message(node), bindings: bindings}
      )
    end)
  end

  @impl Credo.Smell.Check
  def message(_unit, _strategy, _values) do
    "This message carries a collection loaded or built here, copied whole into the receiver. " <>
      "Send a reference or let the receiver load the data."
  end
end
