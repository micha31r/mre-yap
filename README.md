# Transcription

Turns recordings of speech into clean, written text, through an API.

```text
transcription/
├── app/
│   ├── main.py             # starts the API
│   ├── authentication.py   # checks service keys
│   ├── schemas.py          # what requests send and return
│   ├── routes/             # one file for each group of requests
│   └── services/           # the work behind each request
├── database/schema.sql
├── docs/
└── tests/
```

Signing up, logging in and the database connection come from the
[shared library](../shared/README.md).

- [Usage](docs/usage.md): set up, deploying and examples
- [Architecture](docs/architecture.md): how it works
- [Contracts](docs/contracts.md): every request, field and limit
