from motor.motor_asyncio import AsyncIOMotorClient

MONGO_URI = (
    "mongodb+srv://Sarah2002rasheed_db_user:fluentz1234@cluster0.wgtse8g.mongodb.net/"
    "?authSource=admin&retryWrites=true&w=majority&appName=Cluster0"
)

DB_NAME = "chat_app"

mongo_client = AsyncIOMotorClient(
    MONGO_URI,
    tls=True,
    tlsAllowInvalidCertificates=True
)

db = mongo_client[DB_NAME]

