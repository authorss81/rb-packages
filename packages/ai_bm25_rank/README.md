# ai_bm25_rank

Pure Redblue BM25 lexical retrieval for search, keyword ranking, and document
scoring. It provides tokenization, term-frequency counting, smoothed inverse
document frequency, per-document BM25 scoring, and corpus ranking with no FFI,
C shim, or host dependency.

Concept id: `ai.inference.bm25_rank`

The ranking formula follows Okapi BM25 with the common `log(1 + ...)` IDF
smoothing used by [rank_bm25](https://github.com/dorianbrown/rank_bm25)
(Apache-2.0), scikit-learn's `TfidfVectorizer` (BSD-3-Clause), and Lucene
`BM25Similarity` (Apache-2.0).

## Import

```redblue
import ai_bm25_rank to B
```

## API

### `tokenize(value, options)`

Splits text into lowercase lexical terms on any run of characters that are not
Unicode letters or numbers. A list of already-tokenized terms is also accepted.
Empty and punctuation-only inputs return an empty list.

```redblue
expect B.tokenize("The quick, brown FOX!") to be ["the", "quick", "brown", "fox"]
expect B.tokenize("Hello, 世界 42!") to be ["hello", "世界", "42"]
expect B.tokenize(["The", " CAT ", ""]) to be ["the", "cat"]
```

Options:

- `lowercase` (default `yes`) lowercases terms.
- `min_length` (default `1`) drops shorter terms.
- `stopwords` (default `[]`) accepts a list of terms or a comma-separated text.
- `keep_numbers` (default `yes`) controls whether numeric-only terms survive.

```redblue
expect B.tokenize("the cat and the dog", {stopwords: ["the", "and"]}) to be ["cat", "dog"]
expect B.tokenize("a bb ccc", {min_length: 2}) to be ["bb", "ccc"]
```

### `term_freq(value, options)`

Returns a record mapping each term to its count, in first-appearance order. Use
`keys` for the terms and `collections.field` for a count.

```redblue
set counts to B.term_freq("the cat the CAT")
expect keys(counts) to be ["the", "cat"]
expect collections.field(counts, "the") to be 2
expect collections.field(counts, "cat") to be 2
```

### `idf(term, documents, options)`

Returns the smoothed inverse document frequency of `term` in a corpus:

```text
log(1 + (N - df + 0.5) / (df + 0.5))
```

`N` is the number of documents and `df` is the number of documents containing
the term. An empty corpus or an empty term returns `0`.

```redblue
set corpus to ["the cat sat", "the dog sat", "the bird flew"]
expect math.abs(B.idf("cat", corpus) - 0.9808292530117263) < 0.000000001 to be yes
expect math.abs(B.idf("zebra", corpus) - 2.0794415416798357) < 0.000000001 to be yes
```

### `idf_from_counts(document_frequency, document_count)`

Applies the same formula directly to counts. `idf(df, n)` also dispatches to
this form when both arguments are numbers.

```redblue
expect math.abs(B.idf_from_counts(1, 3) - 0.9808292530117263) < 0.000000001 to be yes
expect B.idf(0, 0) to be 0
```

### `score_doc(query, document, corpus, options)`

Scores one document against a query using corpus statistics for IDF and the
average document length. The query and document may be text or token lists.
Repeated query terms are counted once.

```redblue
set corpus to ["cat cat dog", "cat dog dog", "bird bird bird"]
expect math.abs(B.score_doc("cat", "cat cat dog", corpus) - 0.6714337560653366) < 0.000000001 to be yes
expect B.score_doc("cat", "bird bird bird", corpus) to be 0
```

Options:

- `k1` (default `1.5`) controls term-frequency saturation.
- `b` (default `0.75`) controls document-length normalization.
- `use_idf` (default `yes`) can be disabled for a pure TF normalization.

```redblue
expect math.abs(B.score_doc("cat", "cat cat dog", corpus, {k1: 0, b: 0}) - 0.4700036292457356) < 0.000000001 to be yes
```

### `rank_corpus(query, corpus, options)`

Scores every document and returns records `{index, score, document}` sorted by
descending score. Ties keep their original corpus order. An empty corpus returns
an empty list. The optional `limit` / `top_k` option truncates the result.

```redblue
set ranked to B.rank_corpus("cat", ["cat cat dog", "cat dog dog", "bird bird bird"])
expect ranked[0].index to be 0
expect ranked[0].score > ranked[1].score to be yes
expect ranked[2].score to be 0

set top to B.rank_corpus("cat", ["cat", "dog"], {limit: 1})
expect length(top) to be 1
```

`score_doc` and `rank_corpus` accept the same `k1`, `b`, `use_idf`, and
tokenization options. For convenience, `tokenise`, `term_frequencies`,
`inverse_document_frequency`, `score_document`, `bm25_score`,
`rank_documents`, and `rank` are aliases.

## Error behavior

The following conditions raise a catchable Redblue runtime error:

- a non-text/non-list query, document, or token
- a corpus that is not a list of documents
- options that are not a record
- a non-numeric or negative `k1`
- `b` outside the range `0` to `1`
- a non-`yes`/`no` `use_idf`, `lowercase`, or `keep_numbers`
- a negative or fractional `min_length` or `limit`
- a malformed stopword list
- `document_frequency` greater than `document_count`, or negative counts

Use `try`/`catch` when input is untrusted.

```redblue
set caught to no
try
    B.score_doc("cat", "cat", "not a corpus")
catch problem
    set caught to yes
end
expect caught to be yes
```

## Tests

Run the package tests from this directory:

```sh
rb test tests/ai_bm25_rank_test.rb
```

## Attribution

BM25 ranking semantics follow the Okapi BM25 formulation (Robertson and
Zaragoza, 2009) and the implementations in
[rank_bm25](https://github.com/dorianbrown/rank_bm25) (Apache-2.0),
scikit-learn `TfidfVectorizer` (BSD-3-Clause, https://scikit-learn.org), and
Lucene `BM25Similarity` (Apache-2.0, https://lucene.apache.org).
