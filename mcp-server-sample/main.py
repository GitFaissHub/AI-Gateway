from fastapi import FastAPI, Request
from pydantic import BaseModel

app = FastAPI()

class ContextRequest(BaseModel):
    user_id: str
    context: dict

# In-memory context store (for demo)
context_store = {}

@app.post("/v1/context")
async def set_context(req: ContextRequest):
    context_store[req.user_id] = req.context
    return {"status": "ok", "user_id": req.user_id, "context": req.context}

@app.get("/v1/context/{user_id}")
async def get_context(user_id: str):
    return {"user_id": user_id, "context": context_store.get(user_id, {})}
