defmodule Credo.Smell.Predicate.NoNamespace do
  @moduledoc """
  **NNS – No NameSpace** (new).

  True when the first segment of a top-level module name differs from the
  project namespace (the `app:` of `mix.exs`, camelized). Not applied – false –
  to `Mix.Tasks.*` (a Mix convention), to files under `test/`, to `.exs`
  scripts, to nested modules, or when there is no `mix.exs`.
  """
  use Credo.Smell.Predicate,
    key: :nns,
    acronym: "NNS",
    name: "No NameSpace",
    origin: :new,
    granularity: :module

  alias Credo.Smell.Unit

  @impl true
  def compute(unit) do
    %{name: name, written: written} = Unit.get(unit, :module)
    namespace = unit.project && unit.project.namespace
    filename = Unit.filename(unit) || ""

    cond do
      is_nil(namespace) -> false
      name != written -> false
      match?([:Mix, :Tasks | _], name) -> false
      String.ends_with?(filename, ".exs") -> false
      "test" in Path.split(filename) -> false
      true -> Atom.to_string(hd(name)) != namespace
    end
  end
end
