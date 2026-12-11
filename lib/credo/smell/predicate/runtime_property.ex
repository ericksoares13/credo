defmodule Credo.Smell.Predicate.RuntimeProperty do
  @moduledoc """
  **RTP – RunTime Property** (group, widened; exclusion).

  The process models a runtime property: it handles messages
  (`handle_info`), continues work (`handle_continue`), cleans up
  (`terminate`), schedules events (`Process.send_after`, `:timer`), monitors
  or traps exits. The group's rule asked for no `handle_cast`, no
  `handle_info` and no timers.
  """
  use Credo.Smell.Predicate,
    key: :rtp,
    acronym: "RTP",
    name: "RunTime Property",
    origin: :group,
    granularity: :module

  @impl true
  def compute(unit), do: Credo.Smell.GenServerFacts.runtime_property?(unit.node)
end
