import os


from flask import (
    Flask,
    send_from_directory,
    request,
    render_template,
    redirect,
    url_for,
    session,
    flash,
)
from flask_sqlalchemy import SQLAlchemy
from sqlalchemy import text as sql_text
from werkzeug.security import (
    check_password_hash,
    generate_password_hash,
)
from werkzeug.utils import secure_filename


app = Flask(__name__)
app.config.from_object("project.config.Config")
db = SQLAlchemy(app)


PAGE_SIZE = 20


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


@app.context_processor
def inject_current_user():
    return {"current_user": load_current_user()}


@app.route("/")
def index():
    page = request.args.get("page", 1, type=int)
    if page < 1:
        page = 1
    offset = (page - 1) * PAGE_SIZE
    tweets = db.session.execute(
        sql_text(
            "SELECT t.id_tweets, t.created_at, t.text,"
            " u.screen_name, u.name"
            " FROM tweets t"
            " LEFT JOIN users u ON u.id_users = t.id_users"
            " WHERE t.text IS NOT NULL"
            " ORDER BY t.created_at DESC"
            " LIMIT :limit OFFSET :offset"
        ),
        {"limit": PAGE_SIZE, "offset": offset},
    ).fetchall()
    return render_template(
        "index.html",
        tweets=tweets,
        page=page,
        has_next=len(tweets) == PAGE_SIZE,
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
    if query:
        offset = (page - 1) * PAGE_SIZE
        tweets = db.session.execute(
            sql_text(
                "SELECT t.id_tweets, t.created_at, u.screen_name,"
                " ts_headline('english', t.text,"
                " websearch_to_tsquery('english', :hquery),"
                " 'StartSel=<mark>, StopSel=</mark>') AS headline,"
                " ts_rank(to_tsvector('english', t.text),"
                " websearch_to_tsquery('english', :rquery)) AS rank"
                " FROM tweets t"
                " LEFT JOIN users u ON u.id_users = t.id_users"
                " WHERE to_tsvector('english', t.text) @@"
                " websearch_to_tsquery('english', :wquery)"
                " ORDER BY rank DESC, t.created_at DESC"
                " LIMIT :limit OFFSET :offset"
            ),
            {
                "hquery": query,
                "rquery": query,
                "wquery": query,
                "limit": PAGE_SIZE,
                "offset": offset,
            },
        ).fetchall()
        if not tweets:
            suggestions = db.session.execute(
                sql_text(
                    "SELECT word, similarity(word, :squery) AS sim"
                    " FROM ts_stat("
                    "'SELECT to_tsvector(''english'', text)"
                    " FROM tweets')"
                    " WHERE similarity(word, :tquery) > 0.3"
                    " ORDER BY sim DESC LIMIT 5"
                ),
                {"squery": query, "tquery": query},
            ).fetchall()
    return render_template(
        "search.html",
        query=query,
        tweets=tweets,
        suggestions=suggestions,
        page=page,
        has_next=len(tweets) == PAGE_SIZE,
    )


@app.route("/static/<path:filename>")
def staticfiles(filename):
    return send_from_directory(app.config["STATIC_FOLDER"], filename)


@app.route("/media/<path:filename>")
def mediafiles(filename):
    return send_from_directory(app.config["MEDIA_FOLDER"], filename)


@app.route("/upload", methods=["GET", "POST"])
def upload_file():
    if request.method == "POST":
        file = request.files["file"]
        filename = secure_filename(file.filename)
        file.save(os.path.join(app.config["MEDIA_FOLDER"], filename))
    return """
    <!doctype html>
    <title>upload new File</title>
    <form action="" method=post enctype=multipart/form-data>
      <p><input type=file name=file><input type=submit value=Upload>
    </form>
    """
