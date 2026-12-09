# Career and Lifelong Learning Pathway (CaLLP)

CaLLP is a web application designed to connect students and alumni with
external learning resources that support career development and lifelong
learning goals.

The application is implemented using Django and is deployed through AWS
Elastic Beanstalk with an Amazon RDS MySQL database.

## Development Site

The CaLLP development environment is available at:

**https://callp.dev**

The development site uses HTTPS and is hosted through AWS Elastic Beanstalk.

> The development environment is maintained separately from local development databases.

## Technology Overview

CaLLP uses the following technology stack:

```text
Application
├── Python
├── Django 6.1.3
├── MySQL / PyMySQL
└── Brave Search API

Infrastructure
├── AWS Elastic Beanstalk
├── Amazon EC2
├── Amazon RDS
├── AWS Systems Manager Parameter Store
├── Gunicorn
└── nginx

Domain / HTTPS
├── Porkbun DNS
├── callp.dev
├── Let's Encrypt
└── Certbot

Development
├── Docker Compose
├── Git
└── GitHub
```

## Repository Structure

The working Django application uses the repository root as its deployment root.

```text
callp-app/
├── .github/
├── .ebextensions/
├── .platform/
├── docs/
├── infrastructure/
├── config/
├── accounts/
├── career_interests/
├── FooterPages/
├── front_end/
├── resource_discovery/
├── student_dashboard/
├── static/
├── docker/
├── compose.yaml
├── manage.py
├── requirements.txt
├── .env.example
├── Procfile
├── .gitattributes
├── .gitignore
├── CONTRIBUTING.md
├── LICENSE
├── README.md
└── SECURITY.md
```

See [Architecture](docs/ARCHITECTURE.md) for the detailed repository structure
and component responsibilities.

## Documentation

Project documentation is maintained in [`docs/`](docs/).

### Technical Documentation

- [Architecture](docs/ARCHITECTURE.md)  
  Repository organization, Django application structure, component
  responsibilities, and software architecture.

- [Infrastructure](docs/INFRASTRUCTURE.md)  
  AWS infrastructure, Elastic Beanstalk, RDS, networking, security groups,
  IAM, Parameter Store, domain/DNS, HTTPS, and infrastructure lifecycle.

- [AWS Deployment Guide](docs/guides/CaLLP%20AWS%20Deployment%20Guide.pdf)
- [AWS Application Version Quick Update Guide](docs/guides/CaLLP%20AWS%20Application%20Version%20Quick%20Update%20Guide.pdf)
- [Development Database Access](docs/guides/CaLLP%20Development%20Database%20Access.pdf)
- [Database SQL File Management](docs/guides/CaLLP%20Database%20SQL%20File%20Management.pdf)
- [Local Development and Testing Guide](docs/guides/_CaLLP%20Local%20Development%20and%20Testing%20Guide%20%E2%80%94%20Docker%2C%20MySQL%2C%20and%20Django.pdf)
- [Programmer Manual](docs/guides/SE%20-%20Programmer%20Manual.pdf)

### Development Process

- [Git Workflow](docs/guides/git-workflow.md)
  Team branching, Git, and contribution workflow.

- [Contributing](CONTRIBUTING.md)  
  Project contribution expectations and guidelines.

- [Security Policy](SECURITY.md)  
  Security practices and vulnerability reporting information.

### Requirements, Design, and Testing

- [Software Requirements Specification](docs/SE%20-%20Software%20Requirements%20Specification.pdf)  
  Formal CaLLP software requirements specification.

- [Software Design Specification](docs/SE%20-%20Software%20Design%20Specification.pdf)
- [Test Plan](docs/SE%20-%20Test%20Plan.pdf)
- [User Manual](docs/guides/SE%20-%20User%20Manual.pdf)
- [Coding Standards](docs/guides/CaLLP%20Coding%20Standards.pdf)

## Development Architecture

At a high level, the development environment is structured as:

```text
                       Users
                         │
                         │ HTTPS
                         ▼
                     callp.dev
                         │
                    Porkbun DNS
                         │
                         ▼
                Elastic Beanstalk
                         │
                         ▼
                   EC2 / nginx
                         │
                         ▼
                      Django
                         │
                         │ MySQL
                         ▼
                    Amazon RDS
```

The RDS database is provisioned independently from Elastic Beanstalk.
Rebuilding or terminating the Elastic Beanstalk environment therefore does
not intentionally remove the database or its stored data.

For the complete deployment and infrastructure design, see
[Infrastructure](docs/INFRASTRUCTURE.md).

## Local Development

Local development uses Docker Compose for MySQL and a host Python virtual
environment for Django. The repository root contains `manage.py`, `compose.yaml`,
`requirements.txt`, and `.env.example`.

Copy `.env.example` to a local `.env` and configure local credentials. The
MySQL container initializes the CaLLP schema and sample data from
`docker/mysql/init/` on first initialization. Django migrations initialize
Django-managed tables separately.

Follow the [Local Development and Testing Guide](docs/guides/_CaLLP%20Local%20Development%20and%20Testing%20Guide%20%E2%80%94%20Docker%2C%20MySQL%2C%20and%20Django.pdf) for setup and testing.
Do not commit local credentials or use the shared AWS database for routine
local tests.

## Database

The shared development database is hosted using Amazon RDS for MySQL.

Application code connects using a dedicated application database account.
Developer and administrative database accounts are kept separate from the
application account.

Database passwords and other credentials must never be committed to the
repository.

For database setup and initialization procedures, see [Database SQL File Management](docs/guides/CaLLP%20Database%20SQL%20File%20Management.pdf).

For AWS connectivity and developer access procedures, see [Development Database Access](docs/guides/CaLLP%20Development%20Database%20Access.pdf).

## Contributing

Before beginning development work, review:

1. [Contributing Guidelines](CONTRIBUTING.md)
2. [Git Workflow](docs/guides/git-workflow.md)
3. [Architecture](docs/ARCHITECTURE.md)

Infrastructure or database work should also reference:

- [Infrastructure](docs/INFRASTRUCTURE.md)
- [Development Database Access](docs/guides/CaLLP%20Development%20Database%20Access.pdf)
- [Database SQL File Management](docs/guides/CaLLP%20Database%20SQL%20File%20Management.pdf)

Please use the appropriate GitHub issue template when creating bugs, features,
research items, or development tasks.

## Security

Do not commit:

```text
.env files
database passwords
AWS credentials
TLS certificates or private keys
database dumps containing application data
other local secrets
```

See [Security Policy](SECURITY.md) for project security guidance.

## License

See [LICENSE](LICENSE) for project licensing information.
