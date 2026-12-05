# ai_tiktoken

Pure Redblue byte-pair encoding (BPE) tokenizer. It implements tiktoken-style
pre-tokenization, merge-rank BPE encoding, decoding, and token counting. No
capabilities, filesystem access, network access, or host-language calls are
required.

Concept id: `ai_ai_tiktoken`

## Import

```redblue
import ai_tiktoken to T
```

The package ships `modules/ai_tiktoken.rb`, which resolves `import ai_tiktoken`
when tests or programs run from the package root.

## API

### `split_pattern(value, pattern, options)`

Splits text into token chunks. `pattern` may be a regular expression, a list of
regular expressions (joined with `|`), or omitted for the default tiktoken
pre-tokenization pattern:

```text
's|'t|'re|'ve|'m|'ll|'d| ?\pL+| ?\pN+| ?[^\s\pL\pN]+|\s+(?!\S)|\s+
```

The default returns the chunks that the pattern matches. Whitespace runs follow
the GPT-2 rule: all but the last space stay in one chunk, and a trailing space
joins the next word, while runs of other whitespace split one character at a
time:

```redblue
T.split_pattern("hello world")   // ["hello", " world"]
T.split_pattern("don't stop")    // ["don", "'t", " stop"]
T.split_pattern("abc123!?")      // ["abc", "123", "!?"]
T.split_pattern("a   b")         // ["a", "  ", " b"]
T.split_pattern("a\n\nb")        // ["a", "\n", "\n", "b"]
```

Literal delimiters and common whitespace patterns are treated as separators, so
the surrounding text is returned without the delimiter:

```redblue
T.split_pattern("a,b,c", ",")        // ["a", "b", "c"]
T.split_pattern("  a  b  ", "\\s+")  // ["a", "b"]
```

Pass `{mode: "match"}` to force chunk matching or `{mode: "split"}` to force
delimiter splitting:

```redblue
T.split_pattern("a1b22c333", "[0-9]+", {mode: "match"})  // ["1", "22", "333"]
T.split_pattern("a1b22c333", "[0-9]+", {mode: "split"})  // ["a", "b", "c"]
```

An empty pattern returns the individual characters. Leading and trailing empty
separator fields are removed; interior empty fields are preserved.

### `encode_bpe(value, vocab, merges, options)`

Encodes text into a list of token ids. BPE repeatedly merges the adjacent pair
with the lowest merge rank, then merges all non-overlapping occurrences of that
pair. Newly created pairs can therefore trigger an earlier-ranked merge.

With no vocabulary, the tokenizer uses a built-in byte-level vocabulary of 256
UTF-8 byte tokens. ASCII text keeps its byte ids, and non-ASCII text is encoded
as its UTF-8 bytes:

```redblue
T.encode_bpe("hello")        // [104, 101, 108, 108, 111]
T.encode_bpe("héllo")        // UTF-8 byte ids for h, é, l, l, o
```

A custom vocabulary may be any of these shapes:

- A record mapping token text to id: `{a: 0, b: 1, ab: 2}`.
- A record mapping id text to token: `{"0": "a", "1": "b", "2": "ab"}`.
- A list of token texts where the index is the id: `["a", "b", "ab"]`.
- A list of records with `token`/`text` and optional `id`/`index` fields.

Merges may be any of these shapes:

- A list of token pairs in rank order: `[["a", "b"], ["ab", "c"]]`.
- A list of strings: `["a b", "ab c"]`.
- A record mapping pair text to rank.
- A list of records with `first`/`second` fields.

```redblue
set vocab to {a: 0, b: 1, c: 2, ab: 3, bc: 4, abc: 5}
set merges to [["a", "b"], ["b", "c"], ["ab", "c"]]
T.encode_bpe("abcabc", vocab, merges)  // [5, 5]
```

Options:

- `pattern` / `split_pattern` / `token_pattern` — pre-tokenization pattern.
  Defaults to the tiktoken pattern above.
- `split` / `pre_tokenize` — set to `no` to run BPE over the whole text without
  pre-tokenization.
- `byte_level` / `bytes` — `yes` or `no`. Defaults to `yes` for the built-in
  vocabulary and for vocabularies that look like a 256-token byte alphabet.

```redblue
set vocab to {a: 0, b: 1, c: 2, ab: 3}
T.encode_bpe("ab", vocab, [["a", "b"]])  // [3]
```

### `decode_bpe(tokens, vocab, options)`

Decodes a list of token ids, or token text strings, back into text. The same
vocabulary shapes as `encode_bpe` are accepted. With no vocabulary, ids are
interpreted as UTF-8 bytes:

```redblue
T.decode_bpe([104, 101, 108, 108, 111])  // "hello"
T.decode_bpe([5, 5], vocab)              // "abcabc"
```

When byte-level decoding is active, each token character is mapped back through
the GPT-2 bytes-to-unicode alphabet before the byte sequence is converted to
text. Invalid or incomplete UTF-8 byte sequences are replaced with `U+FFFD`
rather than raising, matching tiktoken's streaming-friendly decode behavior. Set
`{byte_level: no}` to join token text directly.

### `count_tokens(value, vocab, merges, options)`

Returns the number of tokens produced by `encode_bpe`. If `value` is already a
list, its length is returned.

```redblue
T.count_tokens("hello")                  // 5
T.count_tokens("abcabc", vocab, merges)  // 2
T.count_tokens([1, 2, 3])                // 3
```

## Error behavior

Passing a non-text value where text is required, an invalid vocabulary or merge
shape, an unknown token id, or a token that is missing from the vocabulary
raises a catchable Redblue runtime error. Use `try`/`catch` when input is
untrusted.

```redblue
set caught to no
try
    T.encode_bpe("b", {a: 0}, [])
catch problem
    set caught to yes
end
expect caught to be yes
```

## Tests

Run the package tests from this directory:

```sh
rb test tests/ai_tiktoken_test.rb
```
