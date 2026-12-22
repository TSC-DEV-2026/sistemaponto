from pydantic_settings import BaseSettings, SettingsConfigDict


class Settings(BaseSettings):
    DATABASE_URL: str
    JWT_SECRET_KEY: str
    JWT_PRIVATE_KEY: str = ""
    JWT_PUBLIC_KEY: str = ""
    JWT_KID: str = "v1"
    JWT_ACCEPT_HS256: bool = True
    JWT_ALGORITHM: str = "EdDSA"
    ACCESS_TOKEN_EXPIRE_MINUTES: int = 15
    REFRESH_TOKEN_EXPIRE_DAYS: int = 30
    ENVIRONMENT: str = "development"
    CORS_ORIGINS: str = "http://localhost:5176"
    PUBLIC_APP_URL: str = "http://localhost:5176"
    # Origem HTTP do bridge no e-mail (Gmail não abre sistemaponto:// direto).
    PUBLIC_MOBILE_APP_URL: str = "http://localhost:8003"
    # Scheme do app; a página /reset-password redireciona para cá.
    MOBILE_APP_DEEP_LINK: str = "sistemaponto://app"
    COOKIE_SECURE: bool = False
    COOKIE_SAMESITE: str = "lax"
    AUTHENTICATOR_BASE_URL: str = "http://localhost:8000"
    AUTHENTICATOR_API_KEY: str

    HELPER_BASE_URL: str = "http://localhost:8001"
    HELPER_API_KEY: str = ""
    # URL que o browser usa para falar com a API do Helper (pode ser a mesma da BASE)
    HELPER_PUBLIC_URL: str = "http://localhost:8001"

    R2_ACCOUNT_ID: str = ""
    R2_ACCESS_KEY_ID: str = ""
    R2_SECRET_ACCESS_KEY: str = ""
    R2_BUCKET: str = ""
    R2_ENDPOINT: str = ""

    SEED_COMPANY_NAME: str = ""
    SEED_ADMIN_CPF: str = ""
    SEED_ADMIN_EMAIL: str = ""
    SEED_ADMIN_FULL_NAME: str = ""
    FISCAL_MAX_DAYS: int = 366
    FISCAL_JOBS_INLINE: bool = False

    model_config = SettingsConfigDict(
        env_file=".env",
        env_file_encoding="utf-8",
        extra="ignore",
    )

    @property
    def cors_origins(self) -> list[str]:
        return [item.strip().rstrip("/") for item in self.CORS_ORIGINS.split(",") if item.strip()]

    @property
    def is_production(self) -> bool:
        return self.ENVIRONMENT == "production"


settings = Settings()
