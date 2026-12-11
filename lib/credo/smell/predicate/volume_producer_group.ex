defmodule Credo.Smell.Predicate.VolumeProducerGroup do
  @moduledoc """
  **VOL₀ – group rule of Large Messages** (group).

  A value carried by the message comes from a "volume producer" of the
  group's list: any `Enum.*`, `File.read!`, `:crypto.strong_rand_bytes`,
  `String.duplicate`.
  """
  use Credo.Smell.Predicate,
    key: :vol0,
    acronym: "VOL₀",
    name: "volume producer (group list)",
    origin: :group,
    granularity: :call

  alias Credo.Smell.AST
  alias Credo.Smell.Predicate.VolumeProducer

  @impl true
  def compute(unit) do
    VolumeProducer.carried_from?(
      unit,
      fn expr ->
        AST.any?(expr, fn n ->
          case AST.remote_call(n) do
            {[:Enum], _, _} -> true
            {[:File], :read!, _} -> true
            {[:crypto], :strong_rand_bytes, _} -> true
            {[:String], :duplicate, _} -> true
            _ -> false
          end
        end)
      end,
      false
    )
  end
end
