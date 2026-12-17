import glob
import os


from flask.cli import FlaskGroup

from project import app, db


cli = FlaskGroup(app)


@cli.command("migrate")
def migrate():
    """Apply the idempotent SQL migrations."""
    directory = os.path.join(os.path.dirname(__file__), "migrations")
    if not os.path.isdir(directory):
        print("no migrations directory found")
        return
    pattern = os.path.join(directory, "[0-9]*.sql")
    for path in sorted(glob.glob(pattern)):
        print("applying " + os.path.basename(path))
        with open(path, encoding="utf-8") as handle:
            statement = handle.read()
        try:
            with db.engine.begin() as connection:
                connection.exec_driver_sql(statement)
        except Exception as error:
            print("failed " + os.path.basename(path) + ": " + str(error))


if __name__ == "__main__":
    cli()
