import os
from typing import List

from dotenv import load_dotenv
from fastapi import FastAPI, HTTPException
from fastapi.middleware.cors import CORSMiddleware
from pydantic import BaseModel, Field

from mistralai import Mistral


load_dotenv()

app = FastAPI(title="CareBrief API", version="0.1.0")

app.add_middleware(
    CORSMiddleware,
    allow_origins=["*"],
    allow_credentials=True,
    allow_methods=["*"],
    allow_headers=["*"],
)

SYSTEM_PROMPT = (
    "Tu es un assistant médical neutre. Analyse les logs du patient et rédige "
    "un rapport structuré en Markdown pour le médecin (Motif, Chronologie, "
    "Intensité, Déclencheurs). Ne pose aucun diagnostic."
)


class SummaryRequest(BaseModel):
    patient_name: str = Field(..., min_length=1)
    logs: List[str] = Field(..., min_length=1)


class SummaryResponse(BaseModel):
    markdown: str


@app.get("/health")
def health_check() -> dict:
    return {"status": "ok"}


@app.post("/api/generate-summary", response_model=SummaryResponse)
def generate_summary(payload: SummaryRequest) -> SummaryResponse:
    api_key = os.getenv("MISTRAL_API_KEY")
    if not api_key:
        raise HTTPException(
            status_code=500,
            detail="Missing MISTRAL_API_KEY in environment variables.",
        )

    if not any(log.strip() for log in payload.logs):
        raise HTTPException(status_code=400, detail="At least one non-empty log is required.")

    client = Mistral(api_key=api_key)

    user_content = (
        f"Patient: {payload.patient_name}\n\n"
        "Logs quotidiens:\n"
        + "\n".join(f"- {log.strip()}" for log in payload.logs if log.strip())
    )

    try:
        response = client.chat.complete(
            model="mistral-small-latest",
            messages=[
                {"role": "system", "content": SYSTEM_PROMPT},
                {"role": "user", "content": user_content},
            ],
            temperature=0.2,
        )
    except Exception as exc:
        error_message = str(exc)
        if "Status 401" in error_message or "Unauthorized" in error_message:
            raise HTTPException(
                status_code=401,
                detail="Mistral API key invalide ou expirée. Vérifie MISTRAL_API_KEY dans .env.",
            ) from exc
        raise HTTPException(status_code=502, detail=f"Mistral API error: {error_message}") from exc

    if not response.choices or not response.choices[0].message.content:
        raise HTTPException(status_code=502, detail="Empty response from Mistral API.")

    markdown = response.choices[0].message.content.strip()
    return SummaryResponse(markdown=markdown)
