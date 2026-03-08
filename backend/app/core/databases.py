from motor.motor_asyncio import AsyncIOMotorClient

MONGO_URI = (
    "mongodb+srv://Sarah2002rasheed_db_user:fluentz1234@cluster0.wgtse8g.mongodb.net/"
    "?authSource=admin&retryWrites=true&w=majority&appName=Cluster0"
)

DB_NAME = "chat_app"

mongo_client = AsyncIOMotorClient(MONGO_URI)
db = mongo_client[DB_NAME]

# Collections
GAME_ITEMS = db["game_items"]        # أسئلة الألعاب
GAME_SESSIONS = db["game_sessions"]  # نتائج اللعب
GAME_SERVED = db["game_served"]      # تسجيل الأسئلة التي تم عرضها
USERS = db["users"]                  # المستخدمين