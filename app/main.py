import os
from datetime import datetime, timezone
from fastapi import FastAPI, HTTPException

app = FastAPI(title="AWS DevSecOps Hardened API", version="1.0.0")


@app.get("/healthz")
def health_check():
    return {
        "status": "HEALTHY",
        "timestamp": datetime.now(timezone.utc).isoformat(),
    }


@app.get("/api/info")
def service_info():
    return {
        "service": "aws-devsecops-fastapi",
        "environment": os.getenv("APP_ENV", "production"),
        "version": os.getenv("APP_VERSION", "v1.0.0"),
        "security_posture": "Non-root container + AWS Secrets Manager injection",
    }


@app.get("/api/secret-status")
def verify_runtime_secret():
    # Reads secret injected dynamically by AWS ECS from AWS Secrets Manager
    secret_val = os.getenv("APP_API_KEY")
    if not secret_val:
        raise HTTPException(status_code=500, detail="Runtime secret not injected")

    # Never return the secret itself—only verify its presence and length
    return {
        "secret_injected": True,
        "source": "AWS Secrets Manager",
        "masked_preview": f"{secret_val[:3]}*** (length: {len(secret_val)})",
    }