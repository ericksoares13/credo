defmodule Credo.Smell.ProcessStart do
  @moduledoc """
  Shared facts for *Unsupervised Process*: calls that start a process and
  whether they can be reached from a supervisor.
  """

  alias Credo.Smell.AST

  @doc """
  If `node` starts a process, returns `%{kind, fun, linked}`: `GenServer.start/2,3`,
  `GenServer.start_link/2,3`, `Agent.start/1,2`, `Agent.start_link/1,2`,
  `Task.start/1,3`, `Task.start_link/1,3`, `spawn/1,3`, `spawn_link/1,3`.
  """
  def call(node) do
    case AST.remote_call(node) do
      {[mod], fun, _} when mod in [:GenServer, :Agent, :Task] and fun in [:start, :start_link] ->
        %{kind: mod, fun: fun, linked: fun == :start_link, node: node}

      {[:Process], fun, _} when fun in [:spawn, :spawn_link] ->
        %{kind: :spawn, fun: fun, linked: fun == :spawn_link, node: node}

      _ ->
        case node do
          {fun, _, [_ | _]} when fun in [:spawn, :spawn_link] ->
            %{kind: :spawn, fun: fun, linked: fun == :spawn_link, node: node}

          _ ->
            nil
        end
    end
  end
end
