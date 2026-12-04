from datetime import datetime

from pydantic import BaseModel


class SupportSessionOut(BaseModel):
    access_token: str
    token_type: str = "Bearer"
    expires_at: datetime
    api_base: str
