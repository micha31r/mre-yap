# Transcription

Turns recordings of speech into clean, written text, through an API.

```text
service/
├── app/
│   ├── main.py             # starts the API
│   ├── authentication.py   # checks session tokens
│   ├── schemas.py          # what requests send and return
│   ├── routes/             # one file for each group of requests
│   ├── services/           # the work behind each request
│   └── default_instructions.txt  # the prompt until an admin saves one
├── database/               # creates the tables, in order
├── tests/
└── web/                    # the website
```

Accounts, two-factor authentication and the database connection come from the
[auth library](https://github.com/micha31r/mre-core/blob/main/auth/README.md).

- [Usage](../docs/service/usage.md): running your own copy, developing and
  examples
- [Architecture](../docs/service/architecture.md): how it works
- [Contracts](../docs/service/contracts.md): every request, field and limit
- [Data collection](../docs/data-collection): what is collected about a person
