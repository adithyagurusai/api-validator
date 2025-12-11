from dataclasses import dataclass
from typing import Dict, List, Optional
from datetime import datetime

@dataclass
class APIRegistration:
    id: str
    name: str
    base_url: str
    created_at: datetime

@dataclass
class APISpecification:
    api_id: str
    spec_json: str  # JSON string of OpenAPI spec
    version_hash: str
    created_at: datetime

@dataclass
class ValidationResult:
    id: str
    api_id: str
    result_json: str  # JSON string of validation details
    passed: bool
    created_at: datetime

@dataclass
class ValidationIssue:
    type: str  # STATUS_CODE_MISMATCH, SCHEMA_VIOLATION, etc.
    path: str  # API endpoint
    expected: str
    actual: str
    description: str
