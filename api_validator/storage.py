import sqlite3
import json
from datetime import datetime
from typing import Optional
from .models import APIRegistration, APISpecification, ValidationResult

class SQLiteStorage:
    def __init__(self, db_path: str = "validation.db"):
        self.db_path = db_path
        self.init_database()
    
    def init_database(self):
        """Initialize database tables"""
        with sqlite3.connect(self.db_path) as conn:
            conn.execute("""
                CREATE TABLE IF NOT EXISTS registered_apis (
                    id TEXT PRIMARY KEY,
                    name TEXT,
                    base_url TEXT,
                    created_at TIMESTAMP
                )
            """)
            
            conn.execute("""
                CREATE TABLE IF NOT EXISTS api_versions (
                    id TEXT PRIMARY KEY,
                    api_id TEXT,
                    spec_json TEXT,
                    version_hash TEXT,
                    created_at TIMESTAMP,
                    FOREIGN KEY (api_id) REFERENCES registered_apis(id)
                )
            """)
            
            conn.execute("""
                CREATE TABLE IF NOT EXISTS validation_results (
                    id TEXT PRIMARY KEY,
                    api_id TEXT,
                    result_json TEXT,
                    passed BOOLEAN,
                    created_at TIMESTAMP,
                    FOREIGN KEY (api_id) REFERENCES registered_apis(id)
                )
            """)
    
    def save_api_registration(self, registration: APIRegistration):
        """Save API registration to database"""
        with sqlite3.connect(self.db_path) as conn:
            conn.execute(
                "INSERT INTO registered_apis VALUES (?, ?, ?, ?)",
                (registration.id, registration.name, registration.base_url, registration.created_at)
            )
    
    def save_api_spec(self, spec: APISpecification):
        """Save API specification to database"""
        with sqlite3.connect(self.db_path) as conn:
            conn.execute(
                "INSERT INTO api_versions VALUES (?, ?, ?, ?, ?)",
                (None, spec.api_id, spec.spec_json, spec.version_hash, spec.created_at)
            )
    
    def save_validation_result(self, result: ValidationResult):
        """Save validation result to database"""
        with sqlite3.connect(self.db_path) as conn:
            conn.execute(
                "INSERT INTO validation_results VALUES (?, ?, ?, ?, ?)",
                (result.id, result.api_id, result.result_json, result.passed, result.created_at)
            )
    
    def get_latest_spec(self, api_id: str) -> Optional[APISpecification]:
        """Get latest specification for an API"""
        with sqlite3.connect(self.db_path) as conn:
            cursor = conn.execute(
                "SELECT api_id, spec_json, version_hash, created_at FROM api_versions WHERE api_id = ? ORDER BY created_at DESC LIMIT 1",
                (api_id,)
            )
            row = cursor.fetchone()
            if row:
                return APISpecification(
                    api_id=row[0], spec_json=row[1], version_hash=row[2], created_at=row[3]
                )
        return None
    
    def get_api_registration(self, api_id: str) -> Optional[APIRegistration]:
        """Get API registration by ID"""
        with sqlite3.connect(self.db_path) as conn:
            cursor = conn.execute(
                "SELECT id, name, base_url, created_at FROM registered_apis WHERE id = ?",
                (api_id,)
            )
            row = cursor.fetchone()
            if row:
                return APIRegistration(
                    id=row[0], name=row[1], base_url=row[2], created_at=row[3]
                )
        return None
