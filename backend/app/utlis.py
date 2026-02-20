from bson import ObjectId


def to_object_id(id_str: str):
    try:
        return ObjectId(id_str)
    except Exception:
        return id_str