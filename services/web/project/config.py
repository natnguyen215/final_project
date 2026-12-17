import os


basedir = os.path.abspath(os.path.dirname(__file__))
appdir = os.path.dirname(basedir)


class Config(object):
    SQLALCHEMY_DATABASE_URI = os.getenv("DATABASE_URL", "sqlite://")
    SQLALCHEMY_TRACK_MODIFICATIONS = False
    SECRET_KEY = os.getenv("SECRET_KEY", "dev-secret-key")
    STATIC_FOLDER = (
        f"{os.getenv('APP_FOLDER', appdir)}/project/static"
    )
    MEDIA_FOLDER = (
        f"{os.getenv('APP_FOLDER', appdir)}/project/media"
    )
