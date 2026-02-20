from bson import ObjectId
import json


class JSONEncoder(json.JSONEncoder):
    def default(self, o):
        if isinstance(o, ObjectId):
            return str(o)
        return json.JSONEncoder.default(self, o)


def fix_json(d: dict):
    if isinstance(d, dict) and "_id" in d:
        try:
            d["_id"] = str(d["_id"])
        except Exception:
            pass
    return d