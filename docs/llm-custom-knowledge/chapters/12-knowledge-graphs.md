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

### Why chunks lose the links

It is worth being precise about why chunk retrieval struggles here,
because it tells you which questions a graph will help with. Chunk
retrieval scores each chunk *on its own* against the question. A chunk
that mentions neither the question's words nor its topic scores low, even
if it holds a link the answer depends on. The Operations page says
nothing about Priya and nothing about travel; its only connection to the
question is through "Logistics Berlin", which is mentioned in another
chunk. No similarity score can see that connection, because it is a
property of two chunks together, not of either one.

A graph stores exactly those connections, and nothing else. It does not
know what the travel policy says in detail, or how the approval process
works. It knows who is connected to whom, and how. That is why the two
kinds of retrieval complement each other.

### Designing the relations

Before building a graph, decide which kinds of entity and which relations
it will hold. This list is sometimes called a *schema* or an *ontology*.
Keep it small, and define every relation in one sentence:

| Relation | From | To | Meaning |
| --- | --- | --- | --- |
| `member_of` | Person | Team | The person belongs to the team |
| `manages` | Person | Team | The person leads the team |
| `part_of` | Team | Team | The team belongs to a larger unit |
| `located_in` | Team or person | Place | Where the team or person is based |
| `approves_travel_for` | Person | Team | The person approves travel requests of the team's members |
| `owns` | Person or team | Document or system | The person or team is responsible for it |

Start from the questions you want to answer, not from everything that
could be recorded. "Who approves my travel?" needs `member_of`, `part_of`,
and `approves_travel_for`. "Who do I ask about the travel policy?" needs
`owns`. A relation that no question needs is a relation you must extract,
check, and keep current for nothing. Five to fifteen relations are enough
for most assistants; you can add more when a failing test question shows
the need.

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

Suppose the HR system can export a list of employees with their team and
role, and a list of teams with the unit they belong to. A few lines turn
both into facts:

```python
# graph_from_hr.py
import csv


def facts_from_hr(people_csv: str, teams_csv: str) -> list[tuple[str, str, str]]:
    """people.csv: name,team,role   teams.csv: team,part_of,travel_approver"""
    facts = []
    with open(people_csv, encoding="utf-8", newline="") as f:
        for row in csv.DictReader(f):
            relation = "manages" if row["role"] == "lead" else "member_of"
            facts.append((row["name"], relation, row["team"]))
    with open(teams_csv, encoding="utf-8", newline="") as f:
        for row in csv.DictReader(f):
            if row["part_of"]:
                facts.append((row["team"], "part_of", row["part_of"]))
            if row["travel_approver"]:
                facts.append((row["travel_approver"], "approves_travel_for", row["team"]))
    return facts
```

The facts are exact because the HR system is the authority on them, and
current because you can export again every night. Every fact also has an
obvious source: the HR system, as of the export date. When an assistant
answers "Mei Lin approves your travel", it can say where that came from.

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

### One entity, one name

Entity resolution sounds like a research problem, and in its general form
it is. For a knowledge assistant, a simple approach goes a long way: keep
a table of the entities you know, each with its official name and the
other names it goes by, and map every extracted name through it.

```python
# entities.py
ALIASES = {
    "Logistics Berlin": ["the logistics team in berlin", "logistics team berlin",
                         "log-ber", "logistics (berlin)"],
    "Operations": ["ops", "operations department", "the operations unit"],
    "Priya Shah": ["priya", "p. shah"],
}
LOOKUP = {alias: name for name, aliases in ALIASES.items() for alias in aliases}
LOOKUP |= {name.lower(): name for name in ALIASES}


def canonical(name: str) -> str | None:
    """The official name for a known entity, or None if it is unknown."""
    return LOOKUP.get(" ".join(name.lower().split()))
```

Run every extracted subject and object through `canonical`. A name that
maps to a known entity joins the graph under its official name. A name
that maps to nothing goes to a review list rather than straight into the
graph: it is either a new entity, which someone should add to the table,
or a variant the table is missing. The official names themselves can
come from the structured sources — the HR system's list of teams is the
best possible list of team names.

For larger collections, an embedding of each entity name helps find
candidates for an unknown name ("Logistic team Berlin" is close to
"Logistics Berlin"), and a person or a model confirms the match. Never
merge automatically on similarity alone: "Logistics Berlin" and
"Logistics Bern" are very similar strings and very different teams.

### Facts with sources and dates

A fact in the graph should carry, like a chunk, where it came from and
when. NetworkX lets every edge hold any attributes you like:

```python
graph.add_edge("Mei Lin", "Logistics Berlin", relation="approves_travel_for",
               source="hr-export", as_of="2026-12-01")
graph.add_edge("Tomás Ruiz", "Logistics Berlin", relation="approves_travel_for",
               source="wiki/logistics-berlin#2", as_of="2025-03-10")
```

Now the conflict from the extraction example is visible and decidable. Two
edges say who approves travel for Logistics Berlin; one comes from the HR
system as of this month, the other from a wiki page edited last year.
Your code can prefer the authoritative source, or the newer date, or show
both to the model with a rule for conflicts, as Chapter 09 did for
chunks. And when the wiki page changes, its facts can be found by their
`source` and removed before the page is extracted again.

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


if __name__ == "__main__":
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

### From facts to an answer

The last step is the same as in Part III: put the facts into the prompt,
marked as sources, and ask the model to answer only from them. Using the
logged-in user as the starting entity removes the weakest step for
questions about "me" and "my":

```python
# graph_answer.py
from graph_query import facts_around, find_entities
from llm import client, CHAT_MODEL

SYSTEM = """\
You answer questions from Fernhill employees. The facts below come from
the company's organisation data, one fact per line, in the form
"subject relation object". Answer only from these facts. Explain the chain
of facts that leads to your answer. If the facts do not answer the
question, say so.

The employee asking is {user}.

<facts>
{facts}
</facts>"""


def answer(question: str, user: str) -> str:
    entities = [user] + [e for e in find_entities(question) if e != user]
    facts = "\n".join(facts_around(entities))
    response = client.chat.completions.create(
        model=CHAT_MODEL,
        temperature=0,
        messages=[
            {"role": "system", "content": SYSTEM.format(user=user, facts=facts)},
            {"role": "user", "content": question},
        ],
    )
    return response.choices[0].message.content


print(answer("Who approves my travel requests?", user="Priya Shah"))
```

The answer should read something like this (illustrative): "Mei Lin
approves your travel requests. You are a member of Logistics Berlin, and
Mei Lin approves travel for Logistics Berlin." The chain of facts in the
answer serves the same purpose as quotes in Chapter 09: the user can see
why the answer is what it is, and check each step.

Relation names such as `approves_travel_for` read well enough to a model.
For users, or for weaker models, you can turn each relation into a short
sentence when formatting the facts: "Mei Lin approves travel requests for
the team Logistics Berlin."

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

In the prompt, keep the two kinds of source apart — a `<facts>` block and
a `<sources>` block — and say what each is. The model can then answer
"Mei Lin approves your travel requests (organisation data); requests must
be submitted two weeks before the trip (travel policy, section Approval)",
which combines both into one answer the user can check.

### The graph as tools

Alternatively, offer the graph as tools (Chapter 11): `find_entity(name)`
and `get_relations(entity)`. The model then walks the graph itself, one
hop at a time, as far as it needs. Two tool descriptions are enough:

| Tool | Description for the model | Returns |
| --- | --- | --- |
| `find_entity` | "Find people, teams, places, and documents by name, including nicknames and abbreviations." | Up to five matching entities, with their official names and kinds |
| `get_relations` | "List all facts about one entity, by its official name: who belongs to it, who leads it, what it is part of." | The facts in which the entity is subject or object |

This suits questions whose number of hops is not known in advance, such
as "who is the most senior person responsible for the travel policy?",
and lets the model combine graph lookups with searches and other tools. It
costs a model call per hop, and small models can lose their way in a large
graph, so the fixed two-hop retrieval above is often the better default,
with the tools as an option for harder questions.

### Graph databases

NetworkX keeps the graph in memory, which suits a few hundred thousand
facts. For larger graphs, or graphs that many applications share and
update, a *graph database* such as Neo4j stores them and offers query
languages for walking them, such as Cypher. Some relational and vector
databases offer graph features too. The ideas of this chapter stay the
same.

In Cypher, the approval question is a pattern that reads almost like the
diagram above:

```text
MATCH (p:Person {name: $name})-[:MEMBER_OF]->(t:Team)<-[:APPROVES_TRAVEL_FOR]-(a:Person)
RETURN a.name AS approver, t.name AS team
```

The pattern says: from the person with the given name, follow a
`MEMBER_OF` arrow to a team, and from there, an `APPROVES_TRAVEL_FOR`
arrow backwards to a person. Such a query can also become a specific tool
(Chapter 11), `get_travel_approver(employee)`, which is often the simplest
and most reliable solution of all when one kind of connected question is
asked very often.

## Keeping the graph current

A graph goes stale like any index, and in a particularly misleading way:
an outdated fact in a graph looks exactly as authoritative as a current
one. Plan updates from the start:

| Source of facts | How to keep it current |
| --- | --- |
| Structured systems | Rebuild the facts from a fresh export on a schedule, such as nightly; replace all facts from that source at once |
| Extracted from documents | When a document changes, delete all facts whose `source` is that document, and extract it again |
| Entered by hand | Give each fact an owner and a review date; facts nobody reviews should expire |

Replacing all facts from one source at once is simpler and safer than
working out which individual facts changed. It also makes deletions
automatic: someone who has left the company is not in tonight's export,
so their facts are gone tomorrow. Chapter 14 explains why that matters
beyond tidiness.

## Evaluating a graph

A graph is evaluated in two layers, like a RAG system:

- **The facts.** For extracted graphs, check a random sample of facts
  against their source chunks: what share is correct (*precision*)? Check
  a few documents by hand for facts that should have been extracted and
  were not (*recall*). For graphs from structured data, both are usually
  close to perfect, which is the point of using them.
- **The answers.** Add multi-hop questions to your test set (Chapter 10),
  with the chain of facts each one needs. Run them with chunk retrieval
  alone, and with graph retrieval added. The graph has earned its place
  if the connected questions improve and nothing else gets worse.

The second comparison is the important one. A beautiful graph that does
not change any test result is a cost, not an asset.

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

## Common mistakes with graphs

Graphs attract ambitious designs, and most of their failures come from
ambition rather than technique:

| Mistake | What happens | Better |
| --- | --- | --- |
| Extracting "everything" from all documents | Thousands of relation types, millions of facts, most of them never used, many of them wrong | A small set of relations, chosen from questions users ask |
| Extracting facts that a system already holds | Two versions of the truth, drifting apart: the HR system and the graph disagree about who leads a team | Load such facts from the system, and extract only what is written nowhere else |
| No entity resolution | "Logistics Berlin" and "LOG-BER" are two nodes; walks stop halfway | A table of names and aliases, with a review list for unknown names |
| Facts without sources | Nobody can check a fact, cite it, or remove it when its document changes | A source and a date on every edge |
| Walking too far | Three or four hops reach half the organisation; the prompt fills with irrelevant facts | Two hops, a limit on the number of facts, and relations chosen for the question |
| Replacing chunk retrieval with the graph | Answers lose details and exact wording that only the chunks contain | Facts for connections, chunks for details, together in the prompt |
| Building the graph before measuring | Months of work for a problem that more chunks or a tool would have solved | Multi-hop test questions first; a graph only if cheaper fixes fail |

The last row is the most common, and the most expensive. A knowledge
graph is a powerful tool for a specific problem. Measure that you have
the problem before building the tool.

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
  and chunk retrieval often misses some of the links, because it scores
  each chunk on its own.
- A knowledge graph stores entities and relations as triples. Design a
  small set of relations from the questions you want to answer.
- Build graphs from structured data where you can. Extracting facts from
  text needs fixed relation types, entity resolution through a table of
  names and aliases, sources and dates on every fact, and checking.
- Retrieval walks from the entities in the question, or the logged-in
  user, to the facts around them, and the model explains the chain.
  Combine graph facts with chunks: facts for the connections, chunks for
  the details and quotes.
- Keep the graph current by replacing all facts from a source at once,
  and evaluate it by the answers it improves.
- GraphRAG-style community summaries help with questions about a whole
  collection, at a high indexing cost.
- Add a graph when your test set shows connected questions failing, and
  after cheaper fixes — more chunks, better context, a specific tool —
  have been tried.
