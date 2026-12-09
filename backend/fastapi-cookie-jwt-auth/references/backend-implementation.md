# Backend implementation (FastAPI, SQLAlchemy 2, PyJWT, pwdlib)

Dependencies: `pyjwt`, `pwdlib[argon2]`, `python-multipart` (for the OAuth2 form).

## Settings with fail-closed secret

```python
class Settings(BaseSettings):
    jwt_secret: SecretStr | None = None
    jwt_algorithm: str = "HS256"
    access_token_minutes: int = 480
    cookie_secure: bool = False

def require_jwt_secret() -> str:
    secret = settings.jwt_secret.get_secret_value() if settings.jwt_secret else ""
    if len(secret) < 32:
        raise RuntimeError("JWT_SECRET must be set to at least 32 characters.")
    return secret

@asynccontextmanager
async def lifespan(_app):
    require_jwt_secret()          # refuse to start without a signing key
    yield
```

Validating at startup (not import) keeps tools like Alembic usable without the secret.

## Passwords and tokens

```python
_hasher = PasswordHash.recommended()                     # Argon2
_DUMMY_HASH = _hasher.hash("dummy-password-for-timing")

def verify_password(password: str, password_hash: str | None) -> bool:
    if password_hash is None:                            # unknown user: same work
        _hasher.verify(password, _DUMMY_HASH)
        return False
    return _hasher.verify(password, password_hash)

def create_access_token(user_id: int, expires_in: timedelta | None = None) -> str:
    now = datetime.now(UTC)
    claims = {"sub": str(user_id), "iat": now,
              "exp": now + (expires_in or timedelta(minutes=settings.access_token_minutes))}
    return jwt.encode(claims, require_jwt_secret(), algorithm=settings.jwt_algorithm)

def decode_access_token(token: str) -> int | None:
    try:
        claims = jwt.decode(token, require_jwt_secret(), algorithms=[settings.jwt_algorithm],
                            options={"require": ["sub", "exp", "iat"]})
        return int(claims["sub"])
    except (jwt.PyJWTError, ValueError):
        return None
```

## Dependencies

```python
SESSION_COOKIE = "app_session"
_bearer = OAuth2PasswordBearer(tokenUrl="/api/auth/token", auto_error=False)

def get_current_user(request: Request, db: Db, bearer: Annotated[str | None, Depends(_bearer)]) -> User:
    token = bearer or request.cookies.get(SESSION_COOKIE)
    user_id = decode_access_token(token) if token else None
    user = db.get(User, user_id) if user_id is not None else None
    if user is None or not user.is_active:
        raise HTTPException(401, "Not authenticated", headers={"WWW-Authenticate": "Bearer"})
    return user

def require_roles(*roles: str):
    def check(user: Annotated[User, Depends(get_current_user)]) -> User:
        if user.role not in roles:
            raise HTTPException(403, "Forbidden")
        return user
    return check

# main.py — protect whole routers
app.include_router(auth.router, prefix="/api")                        # public login/logout
for r in (rooms, reservations):
    app.include_router(r.router, prefix="/api", dependencies=[Depends(get_current_user)])
app.include_router(guests.router, prefix="/api",
                   dependencies=[Depends(require_roles("manager", "front_desk"))])
```

## Routes

```python
@router.post("/login", response_model=UserOut)
def login(body: LoginIn, response: Response, db: Db):
    user = authenticate(db, body.username, body.password)   # one 401 message for all failures
    response.set_cookie(SESSION_COOKIE, create_access_token(user.user_id),
                        max_age=settings.access_token_minutes * 60, httponly=True,
                        secure=settings.cookie_secure, samesite="lax", path="/api")
    return user

@router.post("/token", response_model=TokenOut)            # bearer for /docs and scripts
def token(form: Annotated[OAuth2PasswordRequestForm, Depends()], db: Db): ...

@router.post("/logout", status_code=204)
def logout(response: Response):
    response.delete_cookie(SESSION_COOKIE, path="/api", httponly=True,
                           secure=settings.cookie_secure, samesite="lax")
```

`UserOut` never includes the password hash. `TokenOut` keeps OAuth2's snake_case
`access_token`/`token_type` even if other models use camelCase aliases.

## Accounts

- CLI: `create <username> --role ...`, `set-password`, `deactivate`, `list`; prompt for
  passwords (`getpass`), never take them as arguments; minimum length.
- Demo users created by the seed only when `DEMO_PASSWORD` is set.
