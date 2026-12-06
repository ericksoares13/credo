defmodule Credo.Smell.Unit do
  @moduledoc """
  The piece of code a detection strategy is evaluated on.

    * `:granularity` – `:function_clause`, `:with`, `:call`, `:module`, `:macro`, ...
    * `:node` – the AST of the unit
    * `:ancestors` – path to the root (see `Credo.Smell.AST.walk/3`)
    * `:source_file` – the `Credo.SourceFile`
    * `:lines` – `Credo.SourceFile.lines/1`, cached
    * `:project` – `Credo.Smell.Project` (mix.exs facts and cross-file index)
    * `:data` – facts precomputed by the check and shared by several measures
    * `:trigger` / `:line_no` – how an issue on this unit is reported
  """

  defstruct granularity: nil,
            node: nil,
            ancestors: [],
            source_file: nil,
            lines: [],
            project: nil,
            data: %{},
            trigger: nil,
            line_no: nil,
            column: nil

  @type t :: %__MODULE__{}

  @doc "Reads a precomputed fact, computing (and not caching) it with `fun` when absent."
  def get(%__MODULE__{data: data} = unit, key, fun \\ nil) do
    case Map.fetch(data, key) do
      {:ok, value} -> value
      :error when is_function(fun, 1) -> fun.(unit)
      :error -> nil
    end
  end

  def put(%__MODULE__{data: data} = unit, key, value),
    do: %{unit | data: Map.put(data, key, value)}

  def filename(%__MODULE__{source_file: %{filename: f}}), do: f
  def filename(_), do: nil
end
