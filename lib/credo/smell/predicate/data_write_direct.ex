defmodule Credo.Smell.Predicate.DataWriteDirect do
  @moduledoc """
  **WRT₀ – group rule: write of data directly in the callbacks** (group).

  Like `WRT`, but only looking at the bodies of `change/0`, `up/0` and
  `down/0`, not at the private functions they call.
  """
  use Credo.Smell.Predicate,
    key: :wrt0,
    acronym: "WRT₀",
    name: "WRiTe of data in the callbacks",
    origin: :group,
    granularity: :module

  alias Credo.Smell.Migration
  alias Credo.Smell.Predicate.DataWrite

  @impl true
  def compute(unit), do: DataWrite.writes?(Migration.callback_bodies(unit.node))
end
