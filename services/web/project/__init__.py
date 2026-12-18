from html import escape


from flask import (
    Flask,
    request,
    render_template,
    redirect,
    url_for,
    session,
    flash,
)
from flask_sqlalchemy import SQLAlchemy
from sqlalchemy import text as sql_text
from sqlalchemy.exc import IntegrityError
from werkzeug.security import (
    check_password_hash,
    generate_password_hash,
)


app = Flask(__name__)
app.config.from_object("project.config.Config")
db = SQLAlchemy(app)


PAGE_SIZE = 20


def escape_headline(headline):
    """Escape tweet text and restore ts_headline's <mark> markers."""
    return (
        escape(headline)
        .replace("@@@HLSTART@@@", "<mark>")
        .replace("@@@HLEND@@@", "</mark>")
    )


def load_current_user():
    user_id = session.get("user_id")
    if user_id is None:
        return None
    result = db.session.execute(
        sql_text(
            "SELECT id_users, screen_name FROM users"
            " WHERE id_users = :user_id"
        ),
        {"user_id": user_id},
    )
    return result.fetchone()


def should_suggest(query):
    """Spelling suggestions only make sense for mostly-alphabetic words."""
    letters = sum(1 for char in query if char.isalpha())
    return letters >= 3 and letters * 2 >= len(query)


@app.context_processor
def inject_current_user():
    return {"current_user": load_current_user()}


@app.route("/")
def index():
    page = request.args.get("page", 1, type=int)
    if page < 1:
        page = 1
    offset = (page - 1) * PAGE_SIZE
    rows = db.session.execute(
        sql_text(
            "SELECT t.id_tweets, t.created_at, t.text,"
            " u.screen_name, u.name"
            " FROM ("
            " SELECT id_tweets, id_users, created_at, text"
            " FROM tweets"
            " WHERE text IS NOT NULL"
            " ORDER BY created_at DESC, id_tweets DESC"
            " LIMIT :limit OFFSET :offset"
            " ) t"
            " LEFT JOIN LATERAL ("
            " SELECT screen_name, name FROM users"
            " WHERE id_users = t.id_users"
            " ORDER BY screen_name IS NULL"
            " LIMIT 1"
            " ) u ON true"
            " ORDER BY t.created_at DESC, t.id_tweets DESC"
        ),
        {"limit": PAGE_SIZE + 1, "offset": offset},
    ).fetchall()
    return render_template(
        "index.html",
        tweets=rows[:PAGE_SIZE],
        page=page,
        has_next=len(rows) > PAGE_SIZE,
    )


@app.route("/login", methods=["GET", "POST"])
def login():
    if request.method == "POST":
        username = request.form.get("username", "")
        password = request.form.get("password", "")
        row = db.session.execute(
            sql_text(
                "SELECT id_users, password_hash FROM credentials"
                " WHERE username = :username"
            ),
            {"username": username},
        ).fetchone()
        if row is not None and check_password_hash(
            row.password_hash,
            password,
        ):
            session.clear()
            session["user_id"] = row.id_users
            return redirect(url_for("index"))
        flash("Incorrect username or password")
    return render_template("login.html")


@app.route("/logout")
def logout():
    session.clear()
    return redirect(url_for("index"))


@app.route("/create_account", methods=["GET", "POST"])
def create_account():
    if request.method == "POST":
        username = request.form.get("username", "").strip()
        password = request.form.get("password", "")
        password2 = request.form.get("password2", "")
        existing = db.session.execute(
            sql_text(
                "SELECT 1 FROM credentials WHERE username = :username"
            ),
            {"username": username},
        ).fetchone()
        if not username or not password:
            flash("Username and password are required")
        elif password != password2:
            flash("Passwords do not match")
        elif existing is not None:
            flash("Username is already taken")
        else:
            try:
                user_id = db.session.execute(
                    sql_text("SELECT nextval('users_id_users_seq')")
                ).scalar()
                db.session.execute(
                    sql_text(
                        "INSERT INTO users"
                        " (id_users, created_at, screen_name, name)"
                        " VALUES (:user_id, now(), :name, :name)"
                    ),
                    {"user_id": user_id, "name": username},
                )
                db.session.execute(
                    sql_text(
                        "INSERT INTO credentials"
                        " (id_users, username, password_hash)"
                        " VALUES (:user_id, :username, :password_hash)"
                    ),
                    {
                        "user_id": user_id,
                        "username": username,
                        "password_hash": generate_password_hash(password),
                    },
                )
                db.session.commit()
            except IntegrityError:
                # a concurrent request created the same username first
                db.session.rollback()
                flash("Username is already taken")
            else:
                session.clear()
                session["user_id"] = user_id
                return redirect(url_for("index"))
    return render_template("create_account.html")


@app.route("/create_message", methods=["GET", "POST"])
def create_message():
    user = load_current_user()
    if user is None:
        return redirect(url_for("login"))
    if request.method == "POST":
        body = request.form.get("text", "").strip()
        if not body:
            flash("Message cannot be empty")
        else:
            tweet_id = db.session.execute(
                sql_text("SELECT nextval('tweets_id_tweets_seq')")
            ).scalar()
            db.session.execute(
                sql_text(
                    "INSERT INTO tweets"
                    " (id_tweets, id_users, created_at, text, lang)"
                    " VALUES (:tweet_id, :user_id, now(), :text, 'en')"
                ),
                {
                    "tweet_id": tweet_id,
                    "user_id": user.id_users,
                    "text": body,
                },
            )
            db.session.commit()
            return redirect(url_for("index"))
    return render_template("create_message.html")


@app.route("/search")
def search():
    query = request.args.get("query", "").strip()
    page = request.args.get("page", 1, type=int)
    if page < 1:
        page = 1
    tweets = []
    suggestions = []
    has_next = False
    if query:
        offset = (page - 1) * PAGE_SIZE
        rows = db.session.execute(
            sql_text(
                "SELECT t.id_tweets, t.created_at, u.screen_name,"
                " ts_headline('english', t.text,"
                " websearch_to_tsquery('english', :query),"
                " 'StartSel=@@@HLSTART@@@, StopSel=@@@HLEND@@@')"
                " AS headline"
                " FROM ("
                " SELECT id_tweets, id_users, created_at, text"
                " FROM tweets"
                " WHERE to_tsvector('english', text) @@"
                " websearch_to_tsquery('english', :query)"
                " ORDER BY to_tsvector('english', text)"
                " <=> websearch_to_tsquery('english', :query),"
                " created_at DESC, id_tweets DESC"
                " LIMIT :limit OFFSET :offset"
                " ) t"
                " LEFT JOIN LATERAL ("
                " SELECT screen_name FROM users"
                " WHERE id_users = t.id_users"
                " ORDER BY screen_name IS NULL"
                " LIMIT 1"
                " ) u ON true"
                " ORDER BY to_tsvector('english', t.text)"
                " <=> websearch_to_tsquery('english', :query),"
                " t.created_at DESC, t.id_tweets DESC"
            ),
            {"query": query, "limit": PAGE_SIZE + 1, "offset": offset},
        ).fetchall()
        has_next = len(rows) > PAGE_SIZE
        tweets = [
            {
                "id_tweets": row.id_tweets,
                "created_at": row.created_at,
                "screen_name": row.screen_name,
                "headline": escape_headline(row.headline),
            }
            for row in rows[:PAGE_SIZE]
        ]
        if not tweets and page == 1:
            suggestions = db.session.execute(
                sql_text(
                    "SELECT word FROM search_terms"
                    " WHERE word % :query AND word <> lower(:query)"
                    " AND word ~ '^[a-z]+$'"
                    " ORDER BY similarity(word, :query) DESC, word"
                    " LIMIT 5"
                ),
                {"query": query},
            ).fetchall()
    return render_template(
        "search.html",
        query=query,
        tweets=tweets,
        suggestions=suggestions,
        page=page,
        has_next=has_next,
    )
