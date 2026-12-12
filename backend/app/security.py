import base64, hashlib, hmac, json, secrets, time
from .config import settings
def hash_password(password: str) -> str:
    salt=secrets.token_bytes(16); digest=hashlib.pbkdf2_hmac("sha256",password.encode(),salt,310000)
    return "pbkdf2_sha256$310000$"+base64.urlsafe_b64encode(salt).decode()+"$"+base64.urlsafe_b64encode(digest).decode()
def verify_password(password: str, stored: str) -> bool:
    try:
        algo, rounds, salt, expected=stored.split("$",3)
        if algo!="pbkdf2_sha256": return False
        actual=hashlib.pbkdf2_hmac("sha256",password.encode(),base64.urlsafe_b64decode(salt),int(rounds))
        return hmac.compare_digest(actual,base64.urlsafe_b64decode(expected))
    except (ValueError,TypeError): return False
def create_access_token(user_id: int) -> str:
    payload={"sub":str(user_id),"exp":int(time.time())+settings.access_token_minutes*60}
    body=base64.urlsafe_b64encode(json.dumps(payload,separators=(",",":")).encode()).rstrip(b"=")
    sig=hmac.new(settings.secret_key.encode(),body,hashlib.sha256).digest()
    return body.decode()+"."+base64.urlsafe_b64encode(sig).rstrip(b"=").decode()
def decode_access_token(token: str):
    try:
        body_part,sig=token.split(".",1); body=body_part.encode()
        expected=base64.urlsafe_b64encode(hmac.new(settings.secret_key.encode(),body,hashlib.sha256).digest()).rstrip(b"=").decode()
        if not hmac.compare_digest(sig,expected): return None
        data=json.loads(base64.urlsafe_b64decode(body_part+"="*(-len(body_part)%4)))
        return int(data["sub"]) if int(data["exp"])>=int(time.time()) else None
    except (ValueError,KeyError,TypeError): return None
