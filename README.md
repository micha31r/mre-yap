# Transcription

Turns recordings of speech into clean, written text, through an API.

```text
transcription/
├── app/
│   ├── main.py             # starts the API
│   ├── authentication.py   # checks session tokens
│   ├── schemas.py          # what requests send and return
│   ├── routes/             # one file for each group of requests
│   └── services/           # the work behind each request
├── database/schema.sql
├── docs/
├── tests/
└── default_instructions.txt  # a prompt for admins to start from
```

Accounts, two-factor authentication and the database connection come from the
[auth library](../auth/README.md).

- [Usage](docs/usage.md): set up, deploying and examples
- [Architecture](docs/architecture.md): how it works
- [Contracts](docs/contracts.md): every request, field and limit
