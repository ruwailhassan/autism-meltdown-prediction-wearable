import os
from datetime import datetime
from typing import List, Optional
from fastapi import FastAPI, HTTPException, Depends
from pydantic import BaseModel, ConfigDict
from sqlalchemy import create_engine, Column, Integer, Float, String, DateTime, Boolean
from sqlalchemy.ext.declarative import declarative_base
from sqlalchemy.orm import sessionmaker, Session

# --- DATABASE CONFIGURATION ---
DATABASE_URL = os.getenv("DATABASE_URL")

if not DATABASE_URL:
    raise RuntimeError("DATABASE_URL environment variable is not set. Refusing to start for security.")

# Supabase/Postgres connection pooling optimization
engine = create_engine(
    DATABASE_URL,
    pool_size=5,
    max_overflow=10,
    pool_pre_ping=True
)
SessionLocal = sessionmaker(autocommit=False, autoflush=False, bind=engine)
Base = declarative_base()

# --- SQLALCHEMY MODELS ---
class SensorDataModel(Base):
    __tablename__ = "sensor_data"
    id = Column(Integer, primary_key=True, index=True)
    timestamp = Column(DateTime, default=datetime.utcnow)
    gsr = Column(Integer)
    heart_rate = Column(Integer)
    accel_x = Column(Float)
    accel_y = Column(Float)
    accel_z = Column(Float)
    spo2 = Column(Integer, nullable=True)

class MeltdownEventModel(Base):
    __tablename__ = "meltdown_events"
    id = Column(Integer, primary_key=True, index=True)
    timestamp = Column(DateTime, default=datetime.utcnow)
    confirmed_by_parent = Column(Boolean, default=True)
    notes = Column(String, nullable=True)

# Create tables
Base.metadata.create_all(bind=engine)

# --- PYDANTIC SCHEMAS ---
class SensorData(BaseModel):
    gsr: int
    heart_rate: int
    accel_x: float
    accel_y: float
    accel_z: float
    spo2: Optional[int] = None
    model_config = ConfigDict(from_attributes=True)

class MeltdownEvent(BaseModel):
    confirmed_by_parent: bool = True
    notes: Optional[str] = None
    model_config = ConfigDict(from_attributes=True)

# --- DEPENDENCIES ---
def get_db():
    db = SessionLocal()
    try:
        yield db
    finally:
        db.close()

# --- FASTAPI APP ---
app = FastAPI(title="Autism Meltdown Prediction Backend")

@app.get("/")
async def root():
    return {"message": "Autism Meltdown Prediction API is running with PostgreSQL persistence"}

@app.post("/data/ingest")
async def ingest_data(data: SensorData, db: Session = Depends(get_db)):
    db_data = SensorDataModel(
        gsr=data.gsr,
        heart_rate=data.heart_rate,
        accel_x=data.accel_x,
        accel_y=data.accel_y,
        accel_z=data.accel_z,
        spo2=data.spo2
    )
    db.add(db_data)
    db.commit()
    return {"status": "success"}

@app.post("/events/meltdown")
async def log_meltdown(event: MeltdownEvent, db: Session = Depends(get_db)):
    db_event = MeltdownEventModel(
        confirmed_by_parent=event.confirmed_by_parent,
        notes=event.notes
    )
    db.add(db_event)
    db.commit()
    db.refresh(db_event)
    return {"status": "logged", "id": db_event.id}

@app.get("/events/meltdown")
async def get_meltdowns(db: Session = Depends(get_db)):
    return db.query(MeltdownEventModel).all()

@app.get("/stats")
async def get_stats(db: Session = Depends(get_db)):
    data_count = db.query(SensorDataModel).count()
    event_count = db.query(MeltdownEventModel).count()
    return {
        "data_points": data_count,
        "meltdown_events": event_count
    }
