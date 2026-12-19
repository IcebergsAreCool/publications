# 12 — Knowledge graphs

!!! abstract "In short"
    - Some questions follow connections: a person belongs to a team, the
      team belongs to a department, the department head approves its
      travel. Chunk retrieval finds text that *looks like* the question, and
      often misses the links between facts in different places.
    - A *knowledge graph* stores facts as entities (people, teams, systems)
      and relations between them. Retrieval can then walk from the entities
      in a question to the facts around them.
    - The best graphs come from structured data you already have. A model
      can extract facts from text too, but extraction is costly and makes
      mistakes that need checking.
    - Graph retrieval is a complement to chunk retrieval, not a
      replacement. Add it when your test set shows that connected questions
      fail.

Priya asks Fernhill's assistant: "Who approves my travel requests?" The
assistant knows who Priya is from her login. The answer is in the company's
knowledge, but in pieces:

- An HR page lists Priya Shah as a member of the Logistics team in Berlin.
- The team page says Tomás Ruiz leads Logistics Berlin.
- The travel policy says travel requests are approved by the head of the
  department, not the team lead.
- The Operations page says Mei Lin heads Operations, which includes
  Logistics Berlin.

No chunk contains "Priya" and "approves" together. A search for the
question finds the travel policy's approval rule, perhaps the HR page, but
probably not the Operations page, which never mentions travel or Priya. The
model, given half the chain, guesses: "Your team lead, Tomás Ruiz." Wrong.

Questions like this — that need several facts, linked through shared
entities — are called *multi-hop* questions: each fact is a hop from one
entity to the next. This chapter introduces knowledge graphs, which store
exactly those links, and shows when they are worth the effort.

## Facts as a graph

A *knowledge graph* represents knowledge as *entities* and *relations*. An
entity is a thing with an identity: a person, a team, a place, a product, a
document. A relation connects two entities: Priya Shah *is a member of*
Logistics Berlin. Each fact is a *triple* of subject, relation, and object:

| Subject | Relation | Object |
| --- | --- | --- |
| Priya Shah | member_of | Logistics Berlin |
| Tomás Ruiz | manages | Logistics Berlin |
| Logistics Berlin | located_in | Berlin |
| Mei Lin | approves_travel_for | Logistics Berlin |
| Finance Team | owns | Travel policy |

Drawn as a graph, with entities as points (*nodes*) and relations as arrows
(*edges*), the chain becomes visible:

```mermaid
flowchart LR
    P[Priya Shah] -- member_of --> L[Logistics Berlin]
    J[Jonas Weber] -- member_of --> L
    T[Tomás Ruiz] -- manages --> L
    L -- located_in --> B[Berlin]
    T -- member_of --> O[Operations]
    M[Mei Lin] -- manages --> O
    M -- approves_travel_for --> L
```

From Priya, one hop leads to her team; from the team, one more hop leads to
everyone connected to it, including Mei Lin and her relation
`approves_travel_for`. The answer is two hops away, and the graph makes
those two hops a simple walk.

## Where graphs come from

### From structured data

Often, the graph already exists in all but name. The HR system knows who is
in which team and who manages it. The configuration management database
knows which service runs on which server and who owns it. A product
catalogue knows which parts fit which products. These are lists of
entities and relations, maintained by the people responsible for them.

Turning such data into a graph is straightforward, and the result is exact
and current. If the facts you need for connected questions live in systems
like these, use them. They are far more reliable than anything extracted
from text.

### Extracted from text with a model

When the connections are only written down in prose — meeting notes,
reports, wiki pages — a model can extract them. You give it a passage and a
list of allowed relations, and ask for triples, using structured output:

```python
# extract_graph.py
from typing import Literal

from pydantic import BaseModel

from llm import client, CHAT_MODEL

Relation = Literal["member_of", "manages", "located_in", "approves_travel_for", "owns"]


class Fact(BaseModel):
    subject: str
    relation: Relation
    object: str


class Facts(BaseModel):
    facts: list[Fact]


PROMPT = """\
Extract facts from the text below as (subject, relation, object) triples.
Use only these relations:
- member_of: a person belongs to a team
- manages: a person leads a team
- located_in: a team or person is based in a place
- approves_travel_for: a person or team approves travel requests of a team
- owns: a person or team is responsible for a system or document
Use full names for people and the full, official names of teams.
Extract only facts stated in the text.

<text>
{text}
</text>"""


def extract_facts(text: str) -> list[Fact]:
    completion = client.chat.completions.parse(
        model=CHAT_MODEL,
        temperature=0,
        messages=[{"role": "user", "content": PROMPT.format(text=text)}],
        response_format=Facts,
    )
    return completion.choices[0].message.parsed.facts


if __name__ == "__main__":
    text = ("Priya Shah joined the Logistics team in Berlin in March. "
            "The team is led by Tomás Ruiz, who approves its travel requests.")
    for fact in extract_facts(text):
        print(fact.subject, "--", fact.relation, "->", fact.object)
```

The `Literal` type limits relations to a fixed list, which the server
enforces through the schema. Without such a list, a model invents a new
relation name for every sentence — `leads`, `is_head_of`, `heads_up` — and
the graph falls apart into synonyms.

The example text also shows why extraction needs checking. It says Tomás
Ruiz approves the team's travel requests; the travel policy says the
department head does. A model extracting from this text alone will
faithfully record the claim, and the graph will now hold two conflicting
facts. Extraction copies what the text says, including its mistakes and its
outdated statements.

Extraction has more problems that grow with the collection:

| Problem | Example | Countermeasure |
| --- | --- | --- |
| The same entity under different names | "Logistics Berlin", "the Logistics team in Berlin", "LOG-BER" | A list of known entities with their aliases; merging names after extraction (*entity resolution*) |
| Missed facts | A relation stated indirectly is not extracted | Clear relation definitions; a larger model; spot checks |
| Invented facts | A plausible relation that the text does not state | "Only facts stated in the text"; keep the source chunk with every fact, to check |
| Outdated and conflicting facts | Last year's team lead | Dates on facts; prefer structured sources; resolve conflicts explicitly |
| Cost | One model call per chunk, for the whole collection, again on every change | Extract only from documents that hold relations; use a small model |

Keep the source of every extracted fact — the chunk and document it came
from. It lets you cite the fact in answers, check it, and delete it when its
document changes.

## Answering along connections

Once the graph exists, answering a connected question takes three steps:

1. **Find the entities** in the question. Here, "Priya Shah" — or, since the
   assistant knows who is logged in, the user's own entity.
2. **Collect the facts around them**: every relation within one or two hops.
3. **Give those facts to the model** as text, like retrieved chunks, and
   let it answer.

The NetworkX library (`pip install networkx`) holds a graph in memory and
can walk it:

```python
# graph_query.py
import networkx as nx

FACTS = [
    ("Priya Shah", "member_of", "Logistics Berlin"),
    ("Jonas Weber", "member_of", "Logistics Berlin"),
    ("Tomás Ruiz", "manages", "Logistics Berlin"),
    ("Logistics Berlin", "located_in", "Berlin"),
    ("Tomás Ruiz", "member_of", "Operations"),
    ("Mei Lin", "manages", "Operations"),
    ("Mei Lin", "approves_travel_for", "Logistics Berlin"),
    ("Finance Team", "owns", "Travel policy"),
]

graph = nx.MultiDiGraph()
for subject, relation, obj in FACTS:
    graph.add_edge(subject, obj, relation=relation)


def find_entities(question: str) -> list[str]:
    """Entities whose name appears in the question (a simple matcher)."""
    q = question.lower()
    return [node for node in graph.nodes if node.lower() in q]


def facts_around(entities: list[str], hops: int = 2) -> list[str]:
    """All facts within `hops` steps of the entities, in either direction."""
    undirected = graph.to_undirected(as_view=True)
    nearby = set()
    for entity in entities:
        nearby |= set(nx.single_source_shortest_path_length(undirected, entity, cutoff=hops))
    return [
        f"{s} {data['relation']} {o}"
        for s, o, data in graph.subgraph(nearby).edges(data=True)
    ]


question = "Who approves travel requests for Priya Shah?"
entities = find_entities(question)
print("Entities:", entities)
for fact in facts_around(entities):
    print(" ", fact)
```

```text
Entities: ['Priya Shah']
  Priya Shah member_of Logistics Berlin
  Logistics Berlin located_in Berlin
  Jonas Weber member_of Logistics Berlin
  Tomás Ruiz manages Logistics Berlin
  Mei Lin approves_travel_for Logistics Berlin
```

Within two hops of Priya, the graph holds the fact that answers the
question: Mei Lin approves travel for Logistics Berlin, Priya's team. Put
these five facts into the prompt, and the model answers correctly, and can
explain the chain. Facts three hops away, such as Tomás Ruiz's membership
in Operations, are left out.

The graph is a `MultiDiGraph`: *directed*, because relations have a
direction (Priya is a member of the team, not the reverse), and *multi*,
because two entities can have several relations. The walk ignores
direction, so that it finds both the team Priya belongs to and the people
who manage that team.

Two hops is a common choice. One hop is often too little; three hops, in a
well-connected graph, can reach a large part of the company. Real systems
also limit the number of facts, and prefer some relations over others for a
given question.

The entity matcher is the weakest part of this sketch: it only finds
entities whose exact name appears in the question. Real systems match
aliases, use the logged-in user's identity, or ask a model to pick the
entities from a list of candidates, found with embeddings of the entity
names.

### Combining graph and chunks

Graph facts are short and precise, but they lose detail: "Mei Lin
approves_travel_for Logistics Berlin" does not say that approval is needed
two weeks in advance. So the usual design combines both kinds of retrieval:

```mermaid
flowchart LR
    Q[Question] --> E[Find entities]
    Q --> C[Chunk retrieval<br/>Part III]
    E --> G[Facts within<br/>two hops]
    G --> P[Prompt: facts<br/>and chunks]
    C --> P
    P --> M[Model]
```

The facts provide the connections; the chunks provide the details and the
exact wording to quote. A variant links each fact to the chunk it came
from, and retrieves those chunks along with the facts.

Alternatively, offer the graph as tools (Chapter 11): `find_entity(name)`
and `get_relations(entity)`. The model then walks the graph itself, one
hop at a time, as far as it needs.

### Graph databases

NetworkX keeps the graph in memory, which suits a few hundred thousand
facts. For larger graphs, or graphs that many applications share and
update, a *graph database* such as Neo4j stores them and offers query
languages for walking them, such as Cypher. Some relational and vector
databases offer graph features too. The ideas of this chapter stay the
same.

## GraphRAG: graphs for questions about the whole

A different use of graphs addresses a different weakness of chunk
retrieval: questions about a whole collection. "What are the main
complaints in this year's customer feedback?" has no answer in any single
chunk. Retrieving the top five chunks gives five complaints, not the main
ones.

Microsoft Research published an approach for this in 2024 under the name
*GraphRAG*. In outline: a model extracts entities and relations from every
chunk; the graph is divided into *communities* of closely connected
entities; and a model writes a summary of each community. Questions about
the whole collection are then answered from the community summaries rather
than from individual chunks.

The approach answers such "global" questions much better than chunk
retrieval, but indexing is expensive: many model calls for every chunk,
repeated when documents change. Later variants, such as Microsoft's
LazyGraphRAG, reduce the cost by doing less work up front and more at query
time. Several open-source projects implement these ideas. Consider them if
your users mostly ask about themes and trends across many documents; for
questions with specific answers, the approaches earlier in this chapter and
in Part III are usually enough.

## When a graph is worth it

| Signs a graph will help | Signs it will not |
| --- | --- |
| Test questions that need two or more linked facts fail, although each fact is retrievable on its own | Most questions are answered by a single passage |
| Your domain is full of entities and relations: organisations, systems, parts, contracts, regulations | The knowledge is mainly procedures, explanations, and rules |
| The relations already exist in structured systems | The relations exist only in prose, and change often |
| Users ask about the whole collection: themes, trends, overviews | Users ask for specific facts |

A graph is a second system to build, keep current, and evaluate. Before
building one, check two cheaper fixes: whether chunk retrieval with more
chunks and better chunk context (Chapter 06) already finds all parts of the
chain, and whether a tool over the structured system (Chapter 11) — "get
the approver for an employee" — answers the connected questions directly.

## Summary

- Multi-hop questions need several facts linked through shared entities,
  and chunk retrieval often misses some of the links.
- A knowledge graph stores entities and relations as triples. Retrieval
  walks from the entities in the question to the facts around them.
- Build graphs from structured data where you can. Extracting facts from
  text needs fixed relation types, entity resolution, sources on every
  fact, and checking.
- Combine graph facts with chunks: facts for the connections, chunks for
  the details and quotes.
- GraphRAG-style community summaries help with questions about a whole
  collection, at a high indexing cost.
- Add a graph when your test set shows connected questions failing, and
  after cheaper fixes have been tried.
