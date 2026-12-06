defmodule Credo.Smell.Predicate.AtomConversionFunction do
  @moduledoc """
  **ACF – Atom Conversion Function** (new; narrows `ATC`).

  The atom is created by an explicit conversion function – `String.to_atom/1`,
  `List.to_atom/1`, `:erlang.binary_to_atom/1,2`, `:erlang.list_to_atom/1` –
  called directly, through a pipe or as a capture (`&String.to_atom/1`). It
  leaves out interpolated atoms (`:"user_\#{id}"`), `Module.concat/1,2` and
  JSON decoding with `keys: :atoms`, which the review lists as risks but the
  ExSmell-Gold benchmark labels as smell-free in several examples. Used by the
  `core` strategy so both readings can be compared.
  """
  use Credo.Smell.Predicate,
    key: :acf,
    acronym: "ACF",
    name: "Atom Conversion Function",
    origin: :new,
    granularity: :call

  alias Credo.Smell.Unit

  @impl true
  def compute(unit) do
    case Unit.get(unit, :atom_call) do
      %{interpolated: true} -> false
      %{fun: fun} -> fun in [:to_atom, :binary_to_atom, :list_to_atom]
      nil -> false
    end
  end
end
