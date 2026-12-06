defmodule Credo.Smell.Predicate.LibraryProject do
  @moduledoc """
  **LIB – Library project** (new; shared infrastructure).

  True when the nearest `mix.exs` declares `package:` (hex.pm metadata) in
  `project/0`. Reused by *Using App Configuration for Libraries* and
  *Using Exceptions for Control-flow*. Always false for code without a
  `mix.exs` (e.g. benchmark snippets).
  """
  use Credo.Smell.Predicate,
    key: :lib,
    acronym: "LIB",
    name: "Library project",
    origin: :new,
    granularity: :project

  @impl true
  def compute(unit), do: (unit.project && unit.project.library?) == true
end
