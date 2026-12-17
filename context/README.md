context/assignment.md is the authoritative final project specification.

context/existing_schema.sql is the actual schema of the existing
large normalized Twitter database. It is the authoritative base
database schema for application queries.

context/indexes contains previous homework code for reference only.

The development database must use the same base Twitter schema
as the large database, plus final project migrations and small
test fixtures.

The original Flask homework User model (id, email, active) and
its create_db, seed_db, drop_all and create_all commands are
obsolete and must not be used.

All automated tests must exclusively use natnguyen_finaltest.
The existing large Twitter databases must not be modified.
