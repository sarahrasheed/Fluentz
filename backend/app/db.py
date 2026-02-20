import os
from dotenv import load_dotenv
from sqlalchemy import create_engine
from sqlalchemy.orm import sessionmaker

load_dotenv()

#DB_HOST = os.getenv("DB_HOST", "127.0.0.1")
#DB_PORT = os.getenv("DB_PORT", "3307")
#DB_NAME = os.getenv("DB_NAME", "fluentz")
#DB_USER = os.getenv("DB_USER", "root")
#DB_PASSWORD = os.getenv("DB_PASSWORD", "")

DATABASE_URL = "mysql+pymysql://fluentz_user:IIIIBBBB1234@127.0.0.1:3306/fluentz"
print("My Name is Ibraheem ")
engine = create_engine(DATABASE_URL, pool_pre_ping=True)
print(engine)
print("My Name is Ibraheem 1")
SessionLocal = sessionmaker(bind=engine, autoflush=False, autocommit=False)
print("My Name is Ibraheem 3")
def get_db():
    db = SessionLocal()
    try:
        print("My Name is Ibraheem 4 ")
        yield db
    finally:
        db.close()
